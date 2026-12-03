-- Qualify the outer organization ID explicitly. Without this, an unqualified id
-- inside the membership EXISTS can bind to tn_partner_members.id.
drop policy if exists "tn partner org member read own" on public.tn_partner_organizations;
create policy "tn partner org member read own"
  on public.tn_partner_organizations for select to authenticated
  using (
    public.tn_is_staff()
    or (
      status = 'approved'
      and exists (
        select 1 from public.tn_partner_members m
        where m.organization_id = public.tn_partner_organizations.id
          and m.user_id = (select auth.uid())
          and m.status = 'active'
      )
    )
  );

drop policy if exists "tn partner org member update profile" on public.tn_partner_organizations;
create policy "tn partner org member update profile"
  on public.tn_partner_organizations for update to authenticated
  using (
    exists (
      select 1 from public.tn_partner_members m
      where m.organization_id = public.tn_partner_organizations.id
        and m.user_id = (select auth.uid())
        and m.status = 'active'
        and m.member_role in ('primary_contact','administrator')
    )
  )
  with check (
    exists (
      select 1 from public.tn_partner_members m
      where m.organization_id = public.tn_partner_organizations.id
        and m.user_id = (select auth.uid())
        and m.status = 'active'
        and m.member_role in ('primary_contact','administrator')
    )
  );