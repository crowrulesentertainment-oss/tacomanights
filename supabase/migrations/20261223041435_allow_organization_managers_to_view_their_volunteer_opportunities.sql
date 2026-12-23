drop policy if exists volunteer_opportunities_org_manager_read on public.volunteer_opportunities;
create policy volunteer_opportunities_org_manager_read
on public.volunteer_opportunities for select to authenticated
using (organization_id is not null and private.is_org_manager(organization_id));