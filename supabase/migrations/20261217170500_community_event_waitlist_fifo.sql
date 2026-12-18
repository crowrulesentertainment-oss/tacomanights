create or replace function private.notify_community_event_waitlist_offer()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.status='offered' and old.status is distinct from new.status then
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