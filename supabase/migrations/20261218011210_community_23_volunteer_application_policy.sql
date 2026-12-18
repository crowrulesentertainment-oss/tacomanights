drop policy if exists "partner volunteer applicant create own" on public.tn_partner_volunteer_applications;
create policy "partner volunteer applicant create own" on public.tn_partner_volunteer_applications for insert to authenticated with check(
 volunteer_user_id=(select auth.uid()) and status='applied'
 and exists(select 1 from public.tn_partner_volunteer_opportunities o where o.id=opportunity_id and o.status='published')
);