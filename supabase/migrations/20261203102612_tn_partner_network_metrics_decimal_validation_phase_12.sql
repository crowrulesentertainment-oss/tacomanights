alter table public.tn_partner_initiative_public_results drop constraint if exists tn_partner_public_results_metrics_nonnegative;
alter table public.tn_partner_initiative_public_results add constraint tn_partner_public_results_metrics_nonnegative check(
(not(impact_metrics?'people_reached') or (impact_metrics->>'people_reached')~'^[0-9]+([.][0-9]+)?$') and
(not(impact_metrics?'volunteers') or (impact_metrics->>'volunteers')~'^[0-9]+([.][0-9]+)?$') and
(not(impact_metrics?'events_held') or (impact_metrics->>'events_held')~'^[0-9]+([.][0-9]+)?$') and
(not(impact_metrics?'resources_distributed') or (impact_metrics->>'resources_distributed')~'^[0-9]+([.][0-9]+)?$'));