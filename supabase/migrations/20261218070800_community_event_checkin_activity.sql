create table if not exists public.community_event_checkin_activity (
  id bigint generated always as identity primary key,
  event_id uuid not null references public.community_events(id) on delete cascade,
  attendee_user_id uuid not null,
  actor_user_id uuid,
  action text not null check (action in ('checked_in','checkin_undone')),
  occurred_at timestamptz not null default now()
);

create index if not exists community_event_checkin_activity_event_time_idx
  on public.community_event_checkin_activity(event_id, occurred_at desc);

alter table public.community_event_checkin_activity enable row level security;
revoke all on table public.community_event_checkin_activity from public, anon, authenticated;
grant select on table public.community_event_checkin_activity to authenticated;
grant all on table public.community_event_checkin_activity to service_role;

drop policy if exists "Event hosts read check-in activity" on public.community_event_checkin_activity;
create policy "Event hosts read check-in activity"
on public.community_event_checkin_activity for select to authenticated
using (exists (
  select 1 from public.community_events e
  where e.id = community_event_checkin_activity.event_id
    and e.host_id = (select auth.uid())
));

create or replace function private.log_community_event_checkin_activity()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if tg_op = 'INSERT' then
    insert into public.community_event_checkin_activity(event_id, attendee_user_id, actor_user_id, action, occurred_at)
    values (new.event_id, new.user_id, coalesce(auth.uid(), new.checked_in_by), 'checked_in', coalesce(new.checked_in_at, now()));
    return new;
  elsif tg_op = 'DELETE' then
    insert into public.community_event_checkin_activity(event_id, attendee_user_id, actor_user_id, action, occurred_at)
    values (old.event_id, old.user_id, auth.uid(), 'checkin_undone', now());
    return old;
  end if;
  return null;
end;
$function$;

drop trigger if exists community_event_checkin_activity_insert on public.community_event_checkins;
create trigger community_event_checkin_activity_insert
after insert on public.community_event_checkins
for each row execute function private.log_community_event_checkin_activity();

drop trigger if exists community_event_checkin_activity_delete on public.community_event_checkins;
create trigger community_event_checkin_activity_delete
after delete on public.community_event_checkins
for each row execute function private.log_community_event_checkin_activity();

revoke all on function private.log_community_event_checkin_activity() from public, anon, authenticated;