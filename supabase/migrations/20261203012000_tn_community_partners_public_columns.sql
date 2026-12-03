-- Public partner pages only need the explicitly public organization fields.
-- Keep source submission IDs, staff actor IDs, and internal timestamps unavailable to anon.
revoke select on table public.tn_partner_organizations from anon;
grant select (
  id, slug, name, category, short_description, mission, description,
  service_areas, website, public_contact, status, verification_status, is_published
) on table public.tn_partner_organizations to anon;
