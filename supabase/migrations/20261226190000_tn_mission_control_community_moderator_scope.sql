-- Tacoma Nights: scope Mission Control Community Moderator access.
--
-- This migration deliberately does NOT change public.is_moderator().
-- That legacy helper is used by Academy, awards, leadership, profile,
-- points/badges, event-import and other broader platform capabilities.
-- Mapping the Mission Control Community Moderator role into that helper
-- would silently grant unrelated privileges.
--
-- Instead, this migration grants the existing Mission Control page-scoped
-- permissions directly to the matching community/submissions data paths.
-- No role assignments or member records are changed.

begin;

-- Community page: the existing Mission Control SELECT/UPDATE policies remain
-- in place. Add the explicitly configured delete capability for posts/replies.
drop policy if exists tn_mc_community_delete_posts on public.community_posts;
create policy tn_mc_community_delete_posts
  on public.community_posts
  for delete to authenticated
  using (public.tn_mc_has_page_access('community','delete'));

drop policy if exists tn_mc_community_delete_comments on public.community_comments;
create policy tn_mc_community_delete_comments
  on public.community_comments
  for delete to authenticated
  using (public.tn_mc_has_page_access('community','delete'));

-- Community reports are visible and actionable only to users who have
-- the matching Mission Control Community page permission. Reporters retain
-- their separate own-report read policy.
drop policy if exists tn_mc_community_read_reports on public.community_reports;
create policy tn_mc_community_read_reports
  on public.community_reports
  for select to authenticated
  using (public.tn_mc_has_page_access('community','view'));

drop policy if exists tn_mc_community_update_reports on public.community_reports;
create policy tn_mc_community_update_reports
  on public.community_reports
  for update to authenticated
  using (public.tn_mc_has_page_access('community','update'))
  with check (public.tn_mc_has_page_access('community','update'));

-- The Mission Control Submissions page grants view/create/update but not
-- delete to the Community Moderator role. Only view/update are needed for
-- reviewing existing event submissions; public member submission INSERT
-- remains governed by its existing policy.
drop policy if exists tn_mc_submissions_read_event_submissions on public.tn_event_submissions;
create policy tn_mc_submissions_read_event_submissions
  on public.tn_event_submissions
  for select to authenticated
  using (public.tn_mc_has_page_access('submissions','view'));

drop policy if exists tn_mc_submissions_update_event_submissions on public.tn_event_submissions;
create policy tn_mc_submissions_update_event_submissions
  on public.tn_event_submissions
  for update to authenticated
  using (public.tn_mc_has_page_access('submissions','update'))
  with check (public.tn_mc_has_page_access('submissions','update'));

-- Keep the SECURITY DEFINER review RPC aligned with the same page permission.
-- The legacy platform moderator path remains supported for backwards
-- compatibility; Mission Control moderators qualify only through Submissions
-- page update access. Event-import candidate review is intentionally excluded.
create or replace function public.tn_review_event_submission(
  p_submission_id uuid,
  p_decision text,
  p_admin_note text default null
)
returns uuid
language plpgsql
security definer
set search_path to 'public','auth'
as $function$
declare
  s public.tn_event_submissions%rowtype;
  v_public_id uuid;
begin
  if auth.uid() is null
     or not (
       public.tn_is_site_admin()
       or public.is_moderator()
       or public.tn_mc_has_page_access('submissions','update')
     ) then
    raise exception 'Tacoma Nights administrator or authorized submissions moderator access required';
  end if;

  if p_decision not in ('approve','reject') then
    raise exception 'Decision must be approve or reject';
  end if;

  select * into s
  from public.tn_event_submissions
  where id=p_submission_id
  for update;

  if not found then
    raise exception 'Event submission not found';
  end if;

  if p_decision='approve' then
    insert into public.tn_public_events(
      submission_id,event_name,category,area,start_date,end_date,
      start_time,end_time,venue,cost,event_url,details
    )
    values(
      s.id,s.event_name,s.category,s.area,s.start_date,s.end_date,
      s.start_time,s.end_time,s.venue,s.cost,s.event_url,s.details
    )
    on conflict(submission_id) do update set
      event_name=excluded.event_name,
      category=excluded.category,
      area=excluded.area,
      start_date=excluded.start_date,
      end_date=excluded.end_date,
      start_time=excluded.start_time,
      end_time=excluded.end_time,
      venue=excluded.venue,
      cost=excluded.cost,
      event_url=excluded.event_url,
      details=excluded.details,
      updated_at=now()
    returning id into v_public_id;

    update public.tn_event_submissions
    set status='approved',
        admin_note=nullif(left(coalesce(p_admin_note,''),1000),''),
        reviewed_by=auth.uid(),
        reviewed_at=now(),
        public_event_id=v_public_id,
        updated_at=now()
    where id=s.id;

    return v_public_id;
  else
    update public.tn_event_submissions
    set status='rejected',
        admin_note=nullif(left(coalesce(p_admin_note,''),1000),''),
        reviewed_by=auth.uid(),
        reviewed_at=now(),
        updated_at=now()
    where id=s.id;

    delete from public.tn_public_events where submission_id=s.id;
    return null;
  end if;
end;
$function$;

commit;

-- Post-deployment verification (run separately with a database owner):
-- 1. Confirm public.is_moderator() is unchanged.
-- 2. Confirm the Community Moderator role still has only:
--      community: view/create/update/delete
--      overview: view
--      submissions: view/create/update
-- 3. Confirm no Mission Control Community Moderator assignments were created.
-- 4. In isolated test accounts, verify community moderation and event
--    submission review succeed, while Academy, awards, event-import, member
--    role/tier/status, and company/division administration remain denied.
