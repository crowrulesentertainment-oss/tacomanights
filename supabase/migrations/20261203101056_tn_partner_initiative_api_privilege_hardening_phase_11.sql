revoke all on public.tn_partner_joint_initiatives,public.tn_partner_initiative_tasks,public.tn_partner_initiative_events,public.tn_partner_initiative_messages,public.tn_partner_initiative_campaigns,public.tn_partner_initiative_outcomes from public,anon;
grant select,insert,update on public.tn_partner_joint_initiatives to authenticated;
grant select,insert,update on public.tn_partner_initiative_tasks to authenticated;
grant select,insert,update on public.tn_partner_initiative_events to authenticated;
grant select,insert on public.tn_partner_initiative_messages to authenticated;
grant select,insert,update on public.tn_partner_initiative_campaigns to authenticated;
grant select,insert on public.tn_partner_initiative_outcomes to authenticated;