create or replace function private.enforce_community_event_capacity()
returns trigger language plpgsql security definer set search_path = '' as $$
declare v_capacity integer; v_status text; v_published boolean; v_starts_at timestamptz; v_count integer;
begin
 if auth.uid() is null or auth.uid()<>new.user_id then raise exception 'You can only RSVP for your own account' using errcode='42501'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.event_id::text,0));
 select e.capacity,e.status,e.is_published,e.starts_at into v_capacity,v_status,v_published,v_starts_at from public.community_events e where e.id=new.event_id;
 if not found or v_status<>'published' or not v_published or v_starts_at<=now() then raise exception 'This event is not accepting RSVPs' using errcode='23514'; end if;
 if new.response='going' and v_capacity is not null then
  select coalesce(sum(r.guest_count),0)::integer into v_count from public.community_event_rsvps r where r.event_id=new.event_id and r.response='going' and r.user_id<>new.user_id;
  if v_count+greatest(1,least(coalesce(new.guest_count,1),6))>v_capacity then raise exception 'This event does not have enough remaining capacity for that guest count' using errcode='23514'; end if;
 end if;
 return new;
end; $$;
create or replace function public.community_prevent_capacity_below_rsvps()
returns trigger language plpgsql security definer set search_path = 'pg_catalog' as $$
declare v_going_count bigint;
begin
 if new.capacity is null then return new; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.id::text,0));
 select coalesce(sum(r.guest_count),0) into v_going_count from public.community_event_rsvps r where r.event_id=new.id and r.response='going';
 if v_going_count>new.capacity then raise exception 'Capacity cannot be lower than the number of reserved guest places (%).',v_going_count using errcode='23514'; end if;
 return new;
end; $$;
create or replace function private.validate_community_event_waitlist()
returns trigger language plpgsql security definer set search_path = '' as $$
declare v_capacity integer; v_status text; v_published boolean; v_starts_at timestamptz; v_count integer;
begin
 if auth.uid() is null or auth.uid()<>new.user_id then raise exception 'You can only join the waitlist for your own account' using errcode='42501'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.event_id::text,0));
 select e.capacity,e.status,e.is_published,e.starts_at into v_capacity,v_status,v_published,v_starts_at from public.community_events e where e.id=new.event_id;
 if not found or v_status<>'published' or not v_published or v_starts_at<=now() or v_capacity is null then raise exception 'This event is not accepting waitlist entries' using errcode='23514'; end if;
 if exists(select 1 from public.community_event_rsvps r where r.event_id=new.event_id and r.user_id=new.user_id and r.response='going') then raise exception 'You already have a Going RSVP for this event' using errcode='23514'; end if;
 select coalesce(sum(r.guest_count),0)::integer into v_count from public.community_event_rsvps r where r.event_id=new.event_id and r.response='going';
 if v_count<v_capacity then raise exception 'This event still has available spots. RSVP as Going instead.' using errcode='23514'; end if;
 return new;
end; $$;
create or replace function private.notify_community_event_waitlist_offer()
returns trigger language plpgsql security definer set search_path = '' as $$
declare v_capacity integer; v_going integer; v_offered integer;
begin
 if new.status='offered' and old.status is distinct from new.status then
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.event_id::text,0));
  select e.capacity into v_capacity from public.community_events e where e.id=new.event_id and e.status='published' and e.is_published=true and e.starts_at>now();
  if v_capacity is null then raise exception 'This event is not accepting spot offers' using errcode='23514'; end if;
  select coalesce(sum(r.guest_count),0)::integer into v_going from public.community_event_rsvps r where r.event_id=new.event_id and r.response='going';
  select count(*)::integer into v_offered from public.community_event_waitlist w where w.event_id=new.event_id and w.status='offered';
  if v_going+v_offered>=v_capacity then raise exception 'There is no unreserved spot available to offer' using errcode='23514'; end if;
  if exists(select 1 from public.community_event_waitlist earlier where earlier.event_id=new.event_id and earlier.status='waiting' and (earlier.joined_at,earlier.user_id)<(old.joined_at,old.user_id)) then raise exception 'Offer the available spot to the earliest waitlist member first' using errcode='23514'; end if;
  new.offered_at:=coalesce(new.offered_at,now());
  insert into public.community_notifications(user_id,actor_id,kind,message,target_url) values(new.user_id,auth.uid(),'event_waitlist_offer','A spot may now be available for an event you joined the waitlist for. Open the event to RSVP.','/tacomanights/community.html?tab=events');
 end if;
 return new;
end; $$;