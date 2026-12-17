-- Serialize organizer capacity edits with the existing private RSVP capacity guard.
-- Remove the redundant public RSVP trigger; the pre-existing private trigger already
-- validates ownership, publication status, event start time, and capacity.

drop trigger if exists community_event_rsvp_capacity_guard on public.community_event_rsvps;
drop function if exists public.community_enforce_event_rsvp_capacity();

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

  -- Match the advisory lock used by private.enforce_community_event_capacity().
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(new.id::text, 0)
  );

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

revoke all on function public.community_prevent_capacity_below_rsvps() from public, anon, authenticated;
