create or replace view public.tn_partner_network_performance_dashboard with(security_invoker=true) as
select
 (select count(*) from public.tn_partner_joint_initiatives)::bigint as total_initiatives,
 (select count(*) from public.tn_partner_joint_initiatives where status='completed')::bigint as completed_initiatives,
 (select count(*) from public.tn_partner_initiative_tasks)::bigint as total_tasks,
 (select count(*) from public.tn_partner_initiative_tasks where status='completed')::bigint as completed_tasks,
 (select count(*) from public.tn_partner_initiative_milestones)::bigint as total_milestones,
 (select count(*) from public.tn_partner_initiative_milestones where status='completed')::bigint as completed_milestones,
 (select count(*) from public.tn_partner_initiative_events)::bigint as planned_events,
 (select count(*) from public.tn_partner_initiative_campaigns)::bigint as campaign_plans,
 (select count(*) from public.tn_partner_initiative_messages)::bigint as partner_messages;
grant select on public.tn_partner_network_performance_dashboard to authenticated;