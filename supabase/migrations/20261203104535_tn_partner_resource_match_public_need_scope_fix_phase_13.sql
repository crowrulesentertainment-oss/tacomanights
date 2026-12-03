drop policy if exists tn_partner_resource_matches_provider_insert on public.tn_partner_resource_matches;
create policy tn_partner_resource_matches_provider_insert on public.tn_partner_resource_matches for insert to authenticated
with check(status='proposed' and proposed_by=(select auth.uid()) and responded_by is null and responded_at is null
 and exists(select 1 from public.tn_partner_resource_listings l join public.tn_partner_community_needs n on n.id=tn_partner_resource_matches.need_id
 where l.id=tn_partner_resource_matches.resource_listing_id and l.organization_id=tn_partner_resource_matches.offering_organization_id
 and n.organization_id=tn_partner_resource_matches.requesting_organization_id and l.listing_type='offer' and l.status='published'
 and n.status='published' and n.visibility='public'
 and l.resource_category=case n.need_category when 'venue' then 'venue_space' when 'food_and_supplies' then 'materials' else n.need_category end)
 and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_resource_matches.offering_organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')));