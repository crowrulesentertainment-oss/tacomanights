-- Allow members to submit community needs for staff review without exposing submitter identity.
create table if not exists public.marketplace_need_submissions (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid references public.community_organizations(id) on delete set null,
  submitted_by uuid not null references auth.users(id) on delete cascade,
  title text not null check (char_length(btrim(title)) between 3 and 180),
  category text not null default 'other' check (category in ('housing','food','health','education','youth','employment','transportation','environment','arts_culture','other')),
  service_area text not null check (service_area in ('Tacoma','Pierce County','South Sound')),
  description text not null default '' check (char_length(description) between 20 and 5000),
  urgency text not null default 'normal' check (urgency in ('low','normal','high','urgent')),
  estimated_people_affected integer check (estimated_people_affected is null or estimated_people_affected >= 0),
  skills text[] not null default '{}',
  needed_by date,
  status text not null default 'pending' check (status in ('pending','published','rejected')),
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check ((status='pending' and reviewed_by is null and reviewed_at is null) or status<>'pending')
);
create index if not exists marketplace_need_submissions_public_idx
  on public.marketplace_need_submissions(status,service_area,created_at desc);
create index if not exists marketplace_need_submissions_submitter_idx
  on public.marketplace_need_submissions(submitted_by,created_at desc);
alter table public.marketplace_need_submissions enable row level security;
revoke all on table public.marketplace_need_submissions from anon,public;
grant select(id,organization_id,title,category,service_area,description,urgency,estimated_people_affected,skills,needed_by,status,created_at,updated_at)
  on public.marketplace_need_submissions to anon,authenticated;
grant insert(organization_id,submitted_by,title,category,service_area,description,urgency,estimated_people_affected,skills,needed_by,status)
  on public.marketplace_need_submissions to authenticated;
grant update(status,reviewed_by,reviewed_at,updated_at)
  on public.marketplace_need_submissions to authenticated;
drop policy if exists marketplace_need_submissions_public_read on public.marketplace_need_submissions;
create policy marketplace_need_submissions_public_read
  on public.marketplace_need_submissions for select to anon,authenticated
  using (status='published');
drop policy if exists marketplace_need_submissions_owner_read on public.marketplace_need_submissions;
create policy marketplace_need_submissions_owner_read
  on public.marketplace_need_submissions for select to authenticated
  using (submitted_by=(select auth.uid()) or (select tn_is_admin()));
drop policy if exists marketplace_need_submissions_member_insert on public.marketplace_need_submissions;
create policy marketplace_need_submissions_member_insert
  on public.marketplace_need_submissions for insert to authenticated
  with check (
    submitted_by=(select auth.uid())
    and status='pending'
    and reviewed_by is null
    and reviewed_at is null
    and (organization_id is null or private.is_org_manager(organization_id))
  );
drop policy if exists marketplace_need_submissions_admin_review on public.marketplace_need_submissions;
create policy marketplace_need_submissions_admin_review
  on public.marketplace_need_submissions for update to authenticated
  using ((select tn_is_admin()))
  with check ((select tn_is_admin()) and status in ('published','rejected') and reviewed_by=(select auth.uid()) and reviewed_at is not null);

create table if not exists public.marketplace_need_submission_responses (
  id uuid primary key default gen_random_uuid(),
  submission_id uuid not null references public.marketplace_need_submissions(id) on delete cascade,
  responder_id uuid not null references auth.users(id) on delete cascade,
  message text not null check (char_length(btrim(message)) between 10 and 2000),
  status text not null default 'submitted' check (status in ('submitted','accepted','declined','withdrawn')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (submission_id,responder_id)
);
create index if not exists marketplace_need_submission_responses_submission_idx
  on public.marketplace_need_submission_responses(submission_id,created_at desc);
create index if not exists marketplace_need_submission_responses_responder_idx
  on public.marketplace_need_submission_responses(responder_id,created_at desc);
alter table public.marketplace_need_submission_responses enable row level security;
revoke all on table public.marketplace_need_submission_responses from anon,public;
grant select,insert,update(status) on public.marketplace_need_submission_responses to authenticated;
drop policy if exists marketplace_need_submission_responses_participant_read on public.marketplace_need_submission_responses;
create policy marketplace_need_submission_responses_participant_read
  on public.marketplace_need_submission_responses for select to authenticated
  using (
    responder_id=(select auth.uid())
    or exists (select 1 from public.marketplace_need_submissions s
      where s.id=submission_id and s.submitted_by=(select auth.uid()))
    or (select tn_is_admin())
  );
drop policy if exists marketplace_need_submission_responses_member_insert on public.marketplace_need_submission_responses;
create policy marketplace_need_submission_responses_member_insert
  on public.marketplace_need_submission_responses for insert to authenticated
  with check (
    responder_id=(select auth.uid())
    and status='submitted'
    and exists (select 1 from public.marketplace_need_submissions s
      where s.id=submission_id and s.status='published' and s.submitted_by<>(select auth.uid()))
  );
drop policy if exists marketplace_need_submission_responses_participant_update on public.marketplace_need_submission_responses;
create policy marketplace_need_submission_responses_participant_update
  on public.marketplace_need_submission_responses for update to authenticated
  using (
    (responder_id=(select auth.uid()) and status='submitted')
    or exists (select 1 from public.marketplace_need_submissions s
      where s.id=submission_id and s.submitted_by=(select auth.uid()))
  )
  with check (
    (responder_id=(select auth.uid()) and status='withdrawn')
    or (status in ('accepted','declined') and exists (
      select 1 from public.marketplace_need_submissions s
      where s.id=submission_id and s.submitted_by=(select auth.uid())
    ))
  );
