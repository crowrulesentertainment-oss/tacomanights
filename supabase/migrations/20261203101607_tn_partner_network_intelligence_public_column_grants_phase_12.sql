revoke insert,update,delete on public.tn_partner_community_needs from anon;
revoke insert,update,delete on public.tn_partner_annual_impact_reports from anon;
revoke all on public.tn_partner_initiative_public_results from anon;
grant select(public_slug,title,summary,story,region,category,participating_organizations,impact_metrics,published_at,created_at,status) on public.tn_partner_initiative_public_results to anon;
grant select(id,title,description,need_category,region,urgency,created_at,published_at,status,visibility) on public.tn_partner_community_needs to anon;
grant select(report_year,title,executive_summary,methodology,regional_highlights,metrics,published_at,status) on public.tn_partner_annual_impact_reports to anon;
grant select(status,region,participating_organizations,impact_metrics) on public.tn_partner_initiative_public_results to anon;