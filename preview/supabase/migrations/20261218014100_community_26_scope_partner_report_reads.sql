-- Scope partner impact report visibility to the current user's own active partner organizations.
drop policy if exists "Partner managers read own volunteer impact reports" on public.tn_partner_volunteer_impact_reports;
create policy "Partner managers read own volunteer impact reports"
on public.tn_partner_volunteer_impact_reports for select to authenticated
using (
 exists (
  select 1 from public.tn_partner_members m
  where m.organization_id=tn_partner_volunteer_impact_reports.organization_id
   and m.user_id=(select auth.uid()) and m.status='active'
 )
 or (select public.tn_is_staff())
);