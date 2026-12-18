-- Community 15.0: event-day command center and event-scoped check-in staff
create table if not exists public.community_event_checkin_staff (
 event_id uuid not null references public.community_events(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 assigned_by uuid not null references auth.users(id),
 assigned_at timestamptz not null default now(),
 primary key(event_id,user_id)
);
create index if not exists community_event_checkin_staff_user_event_idx on public.community_event_checkin_staff(user_id,event_id);
alter table public.community_event_checkin_staff enable row level security;
revoke all on public.community_event_checkin_staff from anon,authenticated;
grant select,insert,delete on public.community_event_checkin_staff to authenticated;
create policy "Hosts and assigned staff view event staff" on public.community_event_checkin_staff for select to authenticated using (
 user_id=(select auth.uid()) or exists(select 1 from public.community_events e where e.id=event_id and e.host_id=(select auth.uid()))
);
create policy "Hosts assign event staff" on public.community_event_checkin_staff for insert to authenticated with check (
 assigned_by=(select auth.uid()) and user_id<>(select auth.uid()) and exists(select 1 from public.community_events e where e.id=event_id and e.host_id=(select auth.uid()))
);
create policy "Hosts remove event staff" on public.community_event_checkin_staff for delete to authenticated using (
 exists(select 1 from public.community_events e where e.id=event_id and e.host_id=(select auth.uid()))
);
create policy "Assigned staff read assigned events" on public.community_events for select to authenticated using (
 exists(select 1 from public.community_event_checkin_staff s where s.event_id=community_events.id and s.user_id=(select auth.uid()))
);
create policy "Assigned staff create check-ins" on public.community_event_checkins for insert to authenticated with check (
 checked_in_by=(select auth.uid()) and exists(select 1 from public.community_event_checkin_staff s where s.event_id=community_event_checkins.event_id and s.user_id=(select auth.uid()))
);
create or replace function public.scan_community_event_ticket(p_event_id uuid,p_token text)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare v_actor uuid:=auth.uid(); v_ticket public.community_event_ticket_tokens%rowtype; v_inserted uuid;
begin
 if v_actor is null then raise exception 'authentication_required' using errcode='28000'; end if;
 if not exists(select 1 from public.community_events e where e.id=p_event_id and (e.host_id=v_actor or exists(select 1 from public.community_event_checkin_staff s where s.event_id=e.id and s.user_id=v_actor))) then
  raise exception 'event_host_or_assigned_staff_required' using errcode='42501';
 end if;
 if p_token is null or length(p_token)<>64 then return jsonb_build_object('status','invalid_ticket'); end if;
 select * into v_ticket from public.community_event_ticket_tokens t where t.event_id=p_event_id and t.token_hash=encode(extensions.digest(convert_to(p_token,'UTF8'),'sha256'),'hex') for update;
 if not found then return jsonb_build_object('status','invalid_ticket'); end if;
 if not exists(select 1 from public.community_event_rsvps r where r.event_id=p_event_id and r.user_id=v_ticket.user_id and r.response='going') then return jsonb_build_object('status','rsvp_not_eligible'); end if;
 if v_ticket.used_at is not null or exists(select 1 from public.community_event_checkins c where c.event_id=p_event_id and c.user_id=v_ticket.user_id) then return jsonb_build_object('status','already_checked_in'); end if;
 update public.community_event_ticket_tokens set used_at=now() where event_id=p_event_id and user_id=v_ticket.user_id;
 insert into public.community_event_checkins(event_id,user_id,checked_in_by) values(p_event_id,v_ticket.user_id,v_actor) on conflict(event_id,user_id) do nothing returning user_id into v_inserted;
 if v_inserted is null then return jsonb_build_object('status','already_checked_in'); end if;
 return jsonb_build_object('status','checked_in','checked_in_at',now());
end;$function$;
revoke all on function public.scan_community_event_ticket(uuid,text) from public,anon;
grant execute on function public.scan_community_event_ticket(uuid,text) to authenticated;
create or replace function public.community_event_day_summary(p_event_id uuid)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare v_actor uuid:=auth.uid(); v_summary jsonb;
begin
 if v_actor is null or not exists(select 1 from public.community_events e where e.id=p_event_id and (e.host_id=v_actor or exists(select 1 from public.community_event_checkin_staff s where s.event_id=e.id and s.user_id=v_actor))) then raise exception 'event_host_or_assigned_staff_required' using errcode='42501'; end if;
 select jsonb_build_object('going',count(*) filter(where r.response='going'),'interested',count(*) filter(where r.response='interested'),'cant_make_it',count(*) filter(where r.response='cancelled'),
 'checked_in',(select count(*) from public.community_event_checkins c where c.event_id=p_event_id),'waitlist',(select count(*) from public.community_event_waitlist w where w.event_id=p_event_id and w.status='waiting'))
 into v_summary from public.community_event_rsvps r where r.event_id=p_event_id;
 return coalesce(v_summary,'{"going":0,"interested":0,"cant_make_it":0,"checked_in":0,"waitlist":0}'::jsonb);
end;$function$;
revoke all on function public.community_event_day_summary(uuid) from public,anon;
grant execute on function public.community_event_day_summary(uuid) to authenticated;
