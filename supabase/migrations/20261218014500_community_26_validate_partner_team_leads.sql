-- Only active members of the same organization can be assigned as partner team leads.
drop policy if exists "Partner managers create organization volunteer teams" on public.community_volunteer_teams;
create policy "Partner managers create organization volunteer teams" on public.community_volunteer_teams for insert to authenticated with check (
 created_by=(select auth.uid()) and organization_id is not null
 and exists(select 1 from public.tn_partner_members m where m.organization_id=community_volunteer_teams.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager'))
 and (team_lead is null or exists(select 1 from public.tn_partner_members lead where lead.organization_id=community_volunteer_teams.organization_id and lead.user_id=community_volunteer_teams.team_lead and lead.status='active'))
);
drop policy if exists "Partner managers update organization volunteer teams" on public.community_volunteer_teams;
create policy "Partner managers update organization volunteer teams" on public.community_volunteer_teams for update to authenticated using (
 organization_id is not null and exists(select 1 from public.tn_partner_members m where m.organization_id=community_volunteer_teams.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager'))
) with check (
 organization_id is not null and exists(select 1 from public.tn_partner_members m where m.organization_id=community_volunteer_teams.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager'))
 and (team_lead is null or exists(select 1 from public.tn_partner_members lead where lead.organization_id=community_volunteer_teams.organization_id and lead.user_id=community_volunteer_teams.team_lead and lead.status='active'))
);