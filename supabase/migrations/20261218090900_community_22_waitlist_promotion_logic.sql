create or replace function public.community_volunteer_join_shift(p_shift_id uuid)
returns table(signup_id uuid, signup_status text) language plpgsql security definer set search_path=''
as $$
declare v_shift public.community_volunteer_shifts%rowtype; v_count integer; v_id uuid; v_status text;
begin
 if auth.uid() is null then raise exception 'Sign in to join a volunteer shift'; end if;
 select * into v_shift from public.community_volunteer_shifts where id=p_shift_id and is_published for update;
 if not found then raise exception 'Volunteer shift is not available'; end if;
 if v_shift.starts_at<=now() then raise exception 'This shift has already started'; end if;
 if exists(select 1 from public.community_volunteer_shift_signups where shift_id=p_shift_id and user_id=auth.uid() and status<>'withdrawn') then raise exception 'You already have an active signup for this shift'; end if;
 select count(*) into v_count from public.community_volunteer_shift_signups where shift_id=p_shift_id and status='confirmed';
 v_status:=case when v_shift.capacity is null or v_count<v_shift.capacity then 'confirmed' else 'waitlisted' end;
 insert into public.community_volunteer_shift_signups(shift_id,user_id,status) values(p_shift_id,auth.uid(),v_status)
 on conflict(shift_id,user_id) do update set status=excluded.status,created_at=now(),updated_at=now()
 returning id,status into v_id,v_status;
 return query select v_id,v_status;
end; $$;

create or replace function public.community_volunteer_withdraw_shift(p_signup_id uuid)
returns void language plpgsql security definer set search_path=''
as $$
declare v_shift uuid; v_old_status text;
begin
 select shift_id,status into v_shift,v_old_status from public.community_volunteer_shift_signups where id=p_signup_id and user_id=auth.uid() and status in ('confirmed','waitlisted');
 if v_shift is null then raise exception 'Active signup not found'; end if;
 perform 1 from public.community_volunteer_shifts where id=v_shift for update;
 update public.community_volunteer_shift_signups set status='withdrawn',updated_at=now() where id=p_signup_id and user_id=auth.uid() and status in ('confirmed','waitlisted');
 if v_old_status='confirmed' then
  with next_person as (select id from public.community_volunteer_shift_signups where shift_id=v_shift and status='waitlisted' order by created_at,id limit 1)
  update public.community_volunteer_shift_signups set status='confirmed',updated_at=now() where id in(select id from next_person);
 end if;
end; $$;
revoke all on function public.community_volunteer_join_shift(uuid) from public,anon;
revoke all on function public.community_volunteer_withdraw_shift(uuid) from public,anon;
grant execute on function public.community_volunteer_join_shift(uuid) to authenticated;
grant execute on function public.community_volunteer_withdraw_shift(uuid) to authenticated;