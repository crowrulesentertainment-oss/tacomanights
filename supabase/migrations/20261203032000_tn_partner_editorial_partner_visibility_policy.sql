drop policy if exists tn_partner_editorial_select on public.tn_partner_editorial;
create policy tn_partner_editorial_select on public.tn_partner_editorial for select to authenticated using (
 (partner_visible=true and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_editorial.organization_id and m.user_id=(select auth.uid()) and m.status='active'))
 or exists(select 1 from public.tn_memberships s where s.user_id=(select auth.uid()) and s.status='active' and s.role in ('administrator','producer','editor','moderator'))
);
drop policy if exists tn_partner_editorial_partner_read_consents on public.tn_partner_editorial_consents;
create policy tn_partner_editorial_partner_read_consents on public.tn_partner_editorial_consents for select to authenticated using (
 exists(select 1 from public.tn_partner_editorial e join public.tn_partner_members m on m.organization_id=e.organization_id where e.id=tn_partner_editorial_consents.editorial_id and e.partner_visible=true and m.user_id=(select auth.uid()) and m.status='active')
 or exists(select 1 from public.tn_memberships s where s.user_id=(select auth.uid()) and s.status='active' and s.role in ('administrator','producer','editor','moderator'))
);