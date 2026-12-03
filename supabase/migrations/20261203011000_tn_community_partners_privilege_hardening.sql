-- Tighten API privileges for Tacoma Nights Community Partners.
-- RLS remains enabled; grants are the separate Data API access layer.
revoke all on table public.tn_partner_organizations from anon;
revoke all on table public.tn_partner_members from anon;
revoke all on table public.tn_partner_verification_events from anon;
revoke all on table public.tn_partner_organizations from authenticated;
revoke all on table public.tn_partner_members from authenticated;
revoke all on table public.tn_partner_verification_events from authenticated;

grant select on table public.tn_partner_organizations to anon;
grant select, insert, update, delete on table public.tn_partner_organizations to authenticated;
grant select on table public.tn_partner_members to authenticated;
grant insert, update, delete on table public.tn_partner_members to authenticated;
grant select, insert on table public.tn_partner_verification_events to authenticated;
