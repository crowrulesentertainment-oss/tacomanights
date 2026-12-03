create or replace view public.tn_partner_regional_impact_dashboard with(security_invoker=true) as
with published as(select * from public.tn_partner_initiative_public_results where status='approved')
select (select count(*) from published)::bigint as published_initiatives,
(select count(distinct region) from published)::bigint as regions_represented,
(select count(distinct names.org_name) from published p cross join lateral unnest(p.participating_organizations) as names(org_name))::bigint as participating_organizations,
coalesce((select sum(case when impact_metrics?'people_reached' then (impact_metrics->>'people_reached')::numeric else 0 end) from published),0) as people_reached,
coalesce((select sum(case when impact_metrics?'volunteers' then (impact_metrics->>'volunteers')::numeric else 0 end) from published),0) as volunteers,
coalesce((select sum(case when impact_metrics?'events_held' then (impact_metrics->>'events_held')::numeric else 0 end) from published),0) as events_held,
coalesce((select sum(case when impact_metrics?'resources_distributed' then (impact_metrics->>'resources_distributed')::numeric else 0 end) from published),0) as resources_distributed;
grant select on public.tn_partner_regional_impact_dashboard to anon,authenticated;