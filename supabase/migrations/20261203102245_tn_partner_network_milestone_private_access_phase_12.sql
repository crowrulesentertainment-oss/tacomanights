revoke all on public.tn_partner_initiative_milestones from anon;
revoke all on public.tn_partner_initiative_milestones from public;
grant select,insert,update on public.tn_partner_initiative_milestones to authenticated;