-- Partner self-service opportunity management.
-- Organization ownership is enforced through private.is_org_manager().
drop policy if exists volunteer_opportunities_org_manager_manage on public.volunteer_opportunities;
create policy volunteer_opportunities_org_manager_manage
on public.volunteer_opportunities
for all to authenticated
using (organization_id is not null and private.is_org_manager(organization_id))
with check (
  organization_id is not null
  and private.is_org_manager(organization_id)
  and created_by = (select auth.uid())
);
comment on policy volunteer_opportunities_org_manager_manage on public.volunteer_opportunities is
'Allows active organization owners, admins and coordinators to manage opportunities only for their own organization.';
