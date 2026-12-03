revoke all on public.tn_partner_funding_opportunities from anon,public;
grant select on public.tn_partner_funding_opportunities to anon;
grant select,insert,update,delete on public.tn_partner_funding_opportunities to authenticated;
revoke all on public.tn_partner_funding_interests from anon,public;
grant select,insert,update on public.tn_partner_funding_interests to authenticated;
revoke all on public.tn_partner_resource_matches from anon,public;
grant select,insert,update on public.tn_partner_resource_matches to authenticated;