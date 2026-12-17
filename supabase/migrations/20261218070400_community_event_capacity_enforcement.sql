-- Enforce event attendance capacity for Going RSVPs.
-- Trigger functions use SECURITY DEFINER only to count all RSVP rows despite member-level RLS.
-- They are not callable as ordinary functions; execution is revoked from API roles.

create or replace function public.community_enforce_event_rsvp_capacity()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_capacity integer;
  v_going_count bigint;
begin
  if new.response <> 'going' then
    return new;
  end if;

  -- Serialize all Going RSVP changes for the event before counting.
  select e.capacity
    into v_capacity
    from public.community_events as e
   where e.id = new.event_id
   for update;

  if not found then
    raise exception 'Event not found.' using errcode = '23503';
  end if;

  if v_capacity is null then
    return new;
  end if;

  select count(*)
    into v_going_count
    from public.community_event_rsvps as r
   where r.event_id = new.event_id
     and r.response = 'going'
     and r.user_id <> new.user_id;

  if v_going_count >= v_capacity then
    raise exception 'This event has reached its attendance capacity. Please choose Interested or Can''t Make It.'
      using errcode = '23514';
  end if;

  return new;
end;
$$;

create or replace function public.community_prevent_capacity_below_rsvps()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_going_count bigint;
begin
  if new.capacity is null then
    return new;
  end if;

  select count(*)
    into v_going_count
    from public.community_event_rsvps as r
   where r.event_id = new.id
     and r.response = 'going';

  if v_going_count > new.capacity then
    raise exception 'Capacity cannot be lower than the number of existing Going RSVPs (%).', v_going_count
      using errcode = '23514';
  end if;

  return new;
end;
$$;

revoke all on function public.community_enforce_event_rsvp_capacity() from public, anon, authenticated;
revoke all on function public.community_prevent_capacity_below_rsvps() from public, anon, authenticated;

drop trigger if exists community_event_rsvp_capacity_guard on public.community_event_rsvps;
create trigger community_event_rsvp_capacity_guard
before insert or update of response, event_id
on public.community_event_rsvps
for each row
execute function public.community_enforce_event_rsvp_capacity();

drop trigger if exists community_event_capacity_update_guard on public.community_events;
create trigger community_event_capacity_update_guard
before update of capacity
on public.community_events
for each row
execute function public.community_prevent_capacity_below_rsvps();

comment on function public.community_enforce_event_rsvp_capacity() is
'Enforces event capacity atomically for Going RSVPs. Invoked only by the RSVP table trigger.';
comment on function public.community_prevent_capacity_below_rsvps() is
'Prevents organizers from lowering event capacity below existing Going RSVPs. Invoked only by the event table trigger.';
