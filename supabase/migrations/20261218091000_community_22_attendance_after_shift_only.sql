create or replace function public.community_volunteer_mark_attendance(p_signup_id uuid,p_attended boolean)
returns uuid language plpgsql security definer set search_path=''
as $$
declare v_signup public.community_volunteer_shift_signups%rowtype; v_shift public.community_volunteer_shifts%rowtype; v_attendance uuid; v_impact uuid; v_hours numeric;
begin
 if not public.crowrules_is_admin() then raise exception 'Administrator access required'; end if;
 select * into v_signup from public.community_volunteer_shift_signups where id=p_signup_id for update;
 if not found or v_signup.status<>'confirmed' then raise exception 'Confirmed volunteer signup not found'; end if;
 select * into v_shift from public.community_volunteer_shifts where id=v_signup.shift_id;
 if v_shift.ends_at>now() then raise exception 'Attendance can only be recorded after the shift has ended'; end if;
 if exists(select 1 from public.community_volunteer_shift_attendance where signup_id=p_signup_id) then raise exception 'Attendance has already been recorded'; end if;
 insert into public.community_volunteer_shift_attendance(signup_id,status,marked_by) values(p_signup_id,case when p_attended then 'attended' else 'no_show' end,auth.uid()) returning id into v_attendance;
 if p_attended then
  v_hours:=extract(epoch from (v_shift.ends_at-v_shift.starts_at))/3600;
  insert into public.community_impact_entries(user_id,title,description,hours,service_date,status,review_note,reviewed_by,reviewed_at)
  values(v_signup.user_id,'Volunteer shift: '||v_shift.title,coalesce(v_shift.description,'')||case when v_shift.location<>'' then ' Location: '||v_shift.location else '' end,v_hours,(v_shift.starts_at at time zone 'America/Los_Angeles')::date,'approved','Verified through volunteer shift attendance.',auth.uid(),now())
  returning id into v_impact;
  update public.community_volunteer_shift_attendance set impact_entry_id=v_impact where id=v_attendance;
 end if;
 return v_attendance;
end; $$;
revoke all on function public.community_volunteer_mark_attendance(uuid,boolean) from public,anon;
grant execute on function public.community_volunteer_mark_attendance(uuid,boolean) to authenticated;