revoke all on public.tn_partner_resource_listings from anon;
grant select (id,organization_id,listing_type,resource_category,title,description,service_area,availability,contact_preference,website_url,published_at,created_at) on public.tn_partner_resource_listings to anon;
drop policy if exists tn_partner_resource_owner_insert on public.tn_partner_resource_listings;
create policy tn_partner_resource_owner_insert on public.tn_partner_resource_listings for insert to authenticated with check (
 created_by=(select auth.uid()) and status in ('draft','pending_review') and reviewed_by is null and reviewed_at is null and published_at is null
 and exists (select 1 from public.tn_partner_members m where m.organization_id=tn_partner_resource_listings.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator'))
);
