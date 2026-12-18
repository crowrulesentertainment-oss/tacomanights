create or replace function public.community_volunteer_withdraw_shift(p_signup_id uuid)
returns void language plpgsql security definer set search_path=''
as $$
declare v_shift uuid;
begin
 select shift_id into v_shift from public.community_volunteer_shift_signups where id=p_signup_id and user_id=auth.uid() and status in ('confirmed','waitlisted');
 if v_shift is null then raise exception 'Active signup not found'; end if;
 perform 1 from public.community_volunteer_shifts where id=v_shift for update;
 update public.community_volunteer_shift_signups set status='withdrawn',updated_at=now()
 where id=p_signup_id and user_id=auth.uid() and status in ('confirmed','waitlisted');
 with next_person as (
  select id from public.community_volunteer_shift_signups where shift_id=v_shift and status='waitlisted' order by created_at,id limit 1
 )
 update public.community_volunteer_shift_signups set status='confirmed',updated_at=now() where id in(select id from next_person);
end; $$;