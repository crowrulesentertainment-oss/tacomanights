-- Public awards require explicit opt-in; trigger helpers are not RPC endpoints.
drop policy if exists "public reads published opted in partner awards" on public.tn_partner_volunteer_award_nominations;
create policy "public reads published opted in partner awards" on public.tn_partner_volunteer_award_nominations for select to anon,authenticated using(status='published' and exists(select 1 from public.community_volunteer_profiles p where p.user_id=tn_partner_volunteer_award_nominations.nominee_user_id and p.public_recognition_opt_in=true));
grant select on public.tn_partner_volunteer_award_nominations to anon;
revoke all on function public.tn_volunteer_milestone_trigger() from public,anon,authenticated;
revoke all on function public.tn_refresh_volunteer_milestones(uuid) from public,anon,authenticated;