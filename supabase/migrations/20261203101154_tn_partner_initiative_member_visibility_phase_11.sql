create or replace function private.tn_can_view_initiative_partner_members(p_organization_id uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select (select auth.uid()) is not null and exists(
  select 1 from public.tn_partner_joint_initiatives i
  join public.tn_partner_members caller_member on caller_member.organization_id in (i.organization_a_id,i.organization_b_id)
  where p_organization_id in (i.organization_a_id,i.organization_b_id)
  and caller_member.user_id=(select auth.uid()) and caller_member.status='active'
 );
$$;
revoke all on function private.tn_can_view_initiative_partner_members(uuid) from public,anon,authenticated;
grant usage on schema private to authenticated;
grant execute on function private.tn_can_view_initiative_partner_members(uuid) to authenticated;
drop policy if exists "tn partner members initiative collaborators read" on public.tn_partner_members;
create policy "tn partner members initiative collaborators read" on public.tn_partner_members for select to authenticated
using (user_id=(select auth.uid()) or public.tn_is_staff() or private.tn_can_view_initiative_partner_members(organization_id));