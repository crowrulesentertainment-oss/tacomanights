create or replace function public.community_event_day_summary(p_event_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_actor uuid:=auth.uid(); v_summary jsonb;
begin
 if v_actor is null or not exists(select 1 from public.community_events e where e.id=p_event_id and (e.host_id=v_actor or exists(select 1 from public.community_event_checkin_staff s where s.event_id=e.id and s.user_id=v_actor))) then
  raise exception 'event_host_or_assigned_staff_required' using errcode='42501';
 end if;
 select jsonb_build_object(
  'going',coalesce(sum(r.guest_count) filter(where r.response='going'),0),
  'interested',count(*) filter(where r.response='interested'),
  'cant_make_it',count(*) filter(where r.response='cancelled'),
  'checked_in',(select coalesce(sum(r2.guest_count),0) from public.community_event_rsvps r2 join public.community_event_checkins c on c.event_id=r2.event_id and c.user_id=r2.user_id where r2.event_id=p_event_id and r2.response='going'),
  'waitlist',(select count(*) from public.community_event_waitlist w where w.event_id=p_event_id and w.status='waiting')
 ) into v_summary from public.community_event_rsvps r where r.event_id=p_event_id;
 return coalesce(v_summary,'{"going":0,"interested":0,"cant_make_it":0,"checked_in":0,"waitlist":0}'::jsonb);
end; $$;