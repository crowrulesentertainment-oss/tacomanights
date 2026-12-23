-- Enforce the Mission Control page-permission matrix for volunteer recruitment.
create or replace function public.tn_mc_can_volunteer_recruitment(p_action text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
 select auth.uid() is not null
 and public.tn_is_staff()
 and (
  public.tn_is_admin()
  or exists (
   select 1
   from public.tn_mc_user_roles ur
   join public.tn_mc_role_pages rp on rp.role_id=ur.role_id
   where ur.user_id=auth.uid()
     and rp.page_key='volunteer_recruitment'
     and case p_action
       when 'view' then rp.can_view
       when 'update' then rp.can_update
       else false
     end
  )
 );
$$;
revoke all on function public.tn_mc_can_volunteer_recruitment(text) from public,anon;
grant execute on function public.tn_mc_can_volunteer_recruitment(text) to authenticated;
drop policy if exists "Mission Control staff read volunteer recruitment requests" on public.tn_volunteer_recruitment_requests;
create policy "Mission Control authorized staff read volunteer recruitment requests"
on public.tn_volunteer_recruitment_requests for select to authenticated
using (public.tn_mc_can_volunteer_recruitment('view'));
drop policy if exists "Mission Control staff manage volunteer recruitment requests" on public.tn_volunteer_recruitment_requests;
create policy "Mission Control authorized staff manage volunteer recruitment requests"
on public.tn_volunteer_recruitment_requests for update to authenticated
using (public.tn_mc_can_volunteer_recruitment('update'))
with check (public.tn_mc_can_volunteer_recruitment('update'));
