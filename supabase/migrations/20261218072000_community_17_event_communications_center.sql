-- Community 17.0 — Event Communications Center
create table if not exists public.community_event_communications (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.community_events(id) on delete cascade,
  communication_type text not null check (communication_type in ('announcement','staff_update','post_event_followup')),
  audience text not null check (audience in ('going','interested','all_rsvps','checked_in','staff')),
  title text not null check (char_length(btrim(title)) between 3 and 120),
  body text not null check (char_length(btrim(body)) between 3 and 3000),
  published_by uuid not null references auth.users(id) on delete restrict,
  published_at timestamptz not null default now()
);
create index if not exists community_event_communications_event_idx
  on public.community_event_communications(event_id, published_at desc);
create unique index if not exists community_event_communications_one_followup
  on public.community_event_communications(event_id)
  where communication_type = 'post_event_followup';

alter table public.community_event_communications enable row level security;
drop policy if exists "Event hosts and assigned staff read communications" on public.community_event_communications;
create policy "Event hosts and assigned staff read communications"
on public.community_event_communications for select to authenticated
using (
  exists (select 1 from public.community_events e
          where e.id = community_event_communications.event_id
            and e.host_id = (select auth.uid()))
  or exists (select 1 from public.community_event_checkin_staff s
             where s.event_id = community_event_communications.event_id
               and s.user_id = (select auth.uid()))
);

create or replace function public.publish_community_event_communication(
  p_event_id uuid,
  p_communication_type text,
  p_audience text,
  p_title text,
  p_body text
) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_host uuid;
  v_ends_at timestamptz;
  v_id uuid;
begin
  if v_actor is null then raise exception 'Sign in to send event communications.'; end if;
  if p_communication_type not in ('announcement','staff_update','post_event_followup') then raise exception 'Unsupported communication type.'; end if;
  if p_audience not in ('going','interested','all_rsvps','checked_in','staff') then raise exception 'Unsupported audience.'; end if;
  if char_length(btrim(coalesce(p_title,''))) not between 3 and 120
     or char_length(btrim(coalesce(p_body,''))) not between 3 and 3000 then raise exception 'Title or message length is invalid.'; end if;

  select e.host_id, coalesce(e.ends_at,e.starts_at) into v_host,v_ends_at
  from public.community_events e where e.id = p_event_id;
  if v_host is null then raise exception 'Event not found.'; end if;

  if p_communication_type = 'staff_update' then
    if p_audience <> 'staff' then raise exception 'Staff updates can only target assigned event staff.'; end if;
    if v_actor <> v_host and not exists (select 1 from public.community_event_checkin_staff s where s.event_id=p_event_id and s.user_id=v_actor) then
      raise exception 'Only the host or assigned event staff can send staff updates.';
    end if;
  else
    if v_actor <> v_host then raise exception 'Only the event host can send attendee announcements.'; end if;
    if p_communication_type = 'post_event_followup' then
      if p_audience <> 'checked_in' then raise exception 'Post-event follow-ups target checked-in attendees only.'; end if;
      if v_ends_at > now() then raise exception 'Post-event follow-ups are available after the event ends.'; end if;
    elsif p_audience = 'staff' then raise exception 'Use a staff update to contact event staff.';
    end if;
  end if;

  insert into public.community_event_communications(event_id,communication_type,audience,title,body,published_by)
  values(p_event_id,p_communication_type,p_audience,btrim(p_title),btrim(p_body),v_actor)
  returning id into v_id;

  if p_audience = 'staff' then
    insert into public.community_notifications(user_id,actor_id,kind,message,target_url)
    select s.user_id,v_actor,'event_staff_update',left(btrim(p_title)||': '||btrim(p_body),1000),
      '/tacomanights/preview/community.html?tab=events'
    from public.community_event_checkin_staff s
    where s.event_id=p_event_id and s.user_id<>v_actor
    on conflict do nothing;
  else
    insert into public.community_notifications(user_id,actor_id,kind,message,target_url)
    select distinct r.user_id,v_actor,
      case when p_communication_type='post_event_followup' then 'event_followup' else 'event_announcement' end,
      left(btrim(p_title)||': '||btrim(p_body),1000),
      '/tacomanights/preview/community.html?tab=events'
    from public.community_event_rsvps r
    where r.event_id=p_event_id and r.user_id<>v_actor
      and (
        (p_audience='going' and r.response='going')
        or (p_audience='interested' and r.response='interested')
        or (p_audience='all_rsvps' and r.response in ('going','interested'))
        or (p_audience='checked_in' and exists (
          select 1 from public.community_event_checkins c where c.event_id=p_event_id and c.user_id=r.user_id
        ))
      )
    on conflict do nothing;
  end if;
  return v_id;
end;
$$;
revoke all on function public.publish_community_event_communication(uuid,text,text,text,text) from public,anon;
grant execute on function public.publish_community_event_communication(uuid,text,text,text,text) to authenticated;
grant select on public.community_event_communications to authenticated;
