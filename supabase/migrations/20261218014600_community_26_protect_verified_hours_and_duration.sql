-- Limit service-hour review updates to review fields; preserve volunteer-submitted facts.
revoke update on public.community_volunteer_service_hours from authenticated;
grant update(status,reviewed_by,reviewed_at,review_note) on public.community_volunteer_service_hours to authenticated;
create or replace function public.tn_partner_mark_volunteer_attendance(p_signup_id uuid,p_status text,p_hours numeric default null,p_review_note text default '')
returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare v_user uuid:=auth.uid(); v_signup public.community_volunteer_shift_signups%rowtype; v_shift public.community_volunteer_shifts%rowtype; v_org uuid; v_attendance uuid; v_hours numeric(5,2); v_duration numeric(5,2); v_service_date date;
begin
if v_user is null then raise exception 'Authentication required'; end if;
if p_status not in ('attended','no_show') then raise exception 'Invalid attendance status'; end if;
select * into v_signup from public.community_volunteer_shift_signups where id=p_signup_id;
if not found then raise exception 'Volunteer signup not found'; end if;
select * into v_shift from public.community_volunteer_shifts where id=v_signup.shift_id;
select o.organization_id into v_org from public.tn_partner_volunteer_opportunities o where o.id=v_shift.partner_volunteer_opportunity_id;
if not (public.crowrules_is_admin() or exists(select 1 from public.tn_partner_members m where m.organization_id=v_org and m.user_id=v_user and m.status='active' and m.member_role in ('primary_contact','administrator','manager')) or exists(select 1 from public.community_volunteer_teams t where t.id=v_shift.team_id and t.team_lead=v_user)) then raise exception 'Not authorized for this shift'; end if;
if v_signup.status<>'confirmed' then raise exception 'Only confirmed volunteer signups can be marked'; end if;
insert into public.community_volunteer_shift_attendance(signup_id,status,marked_by,marked_at) values(p_signup_id,p_status,v_user,now()) on conflict(signup_id) do update set status=excluded.status,marked_by=excluded.marked_by,marked_at=excluded.marked_at returning id into v_attendance;
if p_status='attended' then v_duration:=round(extract(epoch from(v_shift.ends_at-v_shift.starts_at))/3600,2); v_hours:=coalesce(p_hours,v_duration);
if v_hours<=0 or v_hours>v_duration then raise exception 'Verified hours cannot exceed the scheduled shift duration'; end if;
v_service_date:=(v_shift.starts_at at time zone 'America/Los_Angeles')::date;
insert into public.community_volunteer_service_hours(user_id,opportunity_id,partner_volunteer_opportunity_id,shift_id,service_date,hours,activity,reflection,status,reviewed_by,reviewed_at,review_note,organization_id,team_id,source_attendance_id)
values(v_signup.user_id,v_shift.opportunity_id,v_shift.partner_volunteer_opportunity_id,v_shift.id,v_service_date,v_hours,v_shift.title,'Verified from recorded shift attendance.','approved',v_user,now(),left(coalesce(p_review_note,''),500),v_org,v_shift.team_id,v_attendance)
on conflict(source_attendance_id) do update set hours=excluded.hours,status='approved',reviewed_by=v_user,reviewed_at=now(),review_note=left(coalesce(p_review_note,''),500),organization_id=v_org,team_id=v_shift.team_id,partner_volunteer_opportunity_id=v_shift.partner_volunteer_opportunity_id;
else delete from public.community_volunteer_service_hours where source_attendance_id=v_attendance; end if; return v_attendance; end $$;
revoke all on function public.tn_partner_mark_volunteer_attendance(uuid,text,numeric,text) from public,anon;
grant execute on function public.tn_partner_mark_volunteer_attendance(uuid,text,numeric,text) to authenticated;