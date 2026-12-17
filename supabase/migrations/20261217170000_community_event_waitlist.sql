-- Community 12.0: event waitlist with host-managed spot offers.
create table if not exists public.community_event_waitlist (
  event_id uuid not null references public.community_events(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  joined_at timestamptz not null default now(),
  status text not null default 'waiting'
    check (status in ('waiting','offered','accepted','withdrawn')),
  offered_at timestamptz,
  accepted_at timestamptz,
  primary key (event_id,user_id)
);

create index if not exists community_event_waitlist_queue_idx
  on public.community_event_waitlist(event_id,joined_at)
  where status='waiting';

alter table public.community_event_waitlist enable row level security;

create or replace function private.validate_community_event_waitlist()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_capacity integer;
  v_status text;
  v_published boolean;
  v_starts_at timestamptz;
  v_count integer;
begin
  if auth.uid() is null or auth.uid() <> new.user_id then
    raise exception 'You can only join the waitlist for your own account' using errcode='42501';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.event_id::text,0));

  select e.capacity,e.status,e.is_published,e.starts_at
    into v_capacity,v_status,v_published,v_starts_at
    from public.community_events e where e.id=new.event_id;

  if not found or v_status<>'published' or not v_published or v_starts_at<=now() or v_capacity is null then
    raise exception 'This event is not accepting waitlist entries' using errcode='23514';
  end if;

  if exists (
    select 1 from public.community_event_rsvps r
    where r.event_id=new.event_id and r.user_id=new.user_id and r.response='going'
  ) then
    raise exception 'You already have a Going RSVP for this event' using errcode='23514';
  end if;

  select count(*)::integer into v_count
    from public.community_event_rsvps r
    where r.event_id=new.event_id and r.response='going';

  if v_count < v_capacity then
    raise exception 'This event still has available spots. RSVP as Going instead.' using errcode='23514';
  end if;

  return new;
end;
$function$;

drop trigger if exists community_event_waitlist_validate on public.community_event_waitlist;
create trigger community_event_waitlist_validate
before insert on public.community_event_waitlist
for each row execute function private.validate_community_event_waitlist();

create or replace function private.notify_community_event_waitlist_offer()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.status='offered' and old.status is distinct from new.status then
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

drop trigger if exists community_event_waitlist_offer_notify on public.community_event_waitlist;
create trigger community_event_waitlist_offer_notify
before update of status on public.community_event_waitlist
for each row execute function private.notify_community_event_waitlist_offer();

drop policy if exists "Members and hosts read event waitlist" on public.community_event_waitlist;
create policy "Members and hosts read event waitlist"
on public.community_event_waitlist for select to authenticated
using (
  user_id=(select auth.uid())
  or exists (
    select 1 from public.community_events e
    where e.id=community_event_waitlist.event_id and e.host_id=(select auth.uid())
  )
);

drop policy if exists "Members join own event waitlist" on public.community_event_waitlist;
create policy "Members join own event waitlist"
on public.community_event_waitlist for insert to authenticated
with check (user_id=(select auth.uid()));

drop policy if exists "Members or hosts leave event waitlist" on public.community_event_waitlist;
create policy "Members or hosts leave event waitlist"
on public.community_event_waitlist for delete to authenticated
using (
  user_id=(select auth.uid())
  or exists (
    select 1 from public.community_events e
    where e.id=community_event_waitlist.event_id and e.host_id=(select auth.uid())
  )
);

drop policy if exists "Event hosts update waitlist offers" on public.community_event_waitlist;
create policy "Event hosts update waitlist offers"
on public.community_event_waitlist for update to authenticated
using (exists (
  select 1 from public.community_events e
  where e.id=community_event_waitlist.event_id and e.host_id=(select auth.uid())
))
with check (exists (
  select 1 from public.community_events e
  where e.id=community_event_waitlist.event_id and e.host_id=(select auth.uid())
));

revoke all on table public.community_event_waitlist from public,anon,authenticated;
grant select,insert,delete on table public.community_event_waitlist to authenticated;
grant update(status,offered_at,accepted_at) on table public.community_event_waitlist to authenticated;
grant all on table public.community_event_waitlist to service_role;
revoke all on function private.validate_community_event_waitlist() from public,anon,authenticated;
revoke all on function private.notify_community_event_waitlist_offer() from public,anon,authenticated;