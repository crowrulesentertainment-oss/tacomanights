create or replace function private.notify_community_event_waitlist_offer()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_capacity integer;
  v_going integer;
  v_offered integer;
begin
  if new.status='offered' and old.status is distinct from new.status then
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.event_id::text,0));

    select e.capacity into v_capacity
    from public.community_events e
    where e.id=new.event_id and e.status='published' and e.is_published=true
      and e.starts_at>now();

    if v_capacity is null then
      raise exception 'This event is not accepting spot offers' using errcode='23514';
    end if;

    select count(*)::integer into v_going
    from public.community_event_rsvps r
    where r.event_id=new.event_id and r.response='going';

    select count(*)::integer into v_offered
    from public.community_event_waitlist w
    where w.event_id=new.event_id and w.status='offered';

    if v_going+v_offered>=v_capacity then
      raise exception 'There is no unreserved spot available to offer' using errcode='23514';
    end if;

    if exists (
      select 1
      from public.community_event_waitlist earlier
      where earlier.event_id=new.event_id
        and earlier.status='waiting'
        and (earlier.joined_at,earlier.user_id) < (old.joined_at,old.user_id)
    ) then
      raise exception 'Offer the available spot to the earliest waitlist member first' using errcode='23514';
    end if;

    new.offered_at := coalesce(new.offered_at,now());
    insert into public.community_notifications(user_id,actor_id,kind,message,target_url)
    values (
      new.user_id,
      auth.uid(),
      'event_waitlist_offer',
      'A spot may now be available for an event you joined the waitlist for. Open the event to RSVP.',
      '/tacomanights/community.html?tab=events'
    );
  end if;
  return new;
end;
$function$;
revoke all on function private.notify_community_event_waitlist_offer() from public,anon,authenticated;