drop policy if exists golden_crow_admin_manage_results on public.community_golden_crow_results;

create policy golden_crow_admin_manage_results
on public.community_golden_crow_results
for update
to authenticated
using (public.tn_is_admin())
with check (public.tn_is_admin());
