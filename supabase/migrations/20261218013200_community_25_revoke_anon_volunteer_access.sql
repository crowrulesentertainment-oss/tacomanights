-- Revoke inherited default privileges on private volunteer records.
revoke all on public.community_volunteer_profiles, public.community_volunteer_service_hours, public.community_volunteer_teams, public.community_volunteer_team_members, public.community_volunteer_recognition from anon, public;
grant select, insert, update on public.community_volunteer_profiles to authenticated;
grant select, insert, update on public.community_volunteer_service_hours to authenticated;
grant select, insert, delete on public.community_volunteer_teams to authenticated;
grant select, insert, delete on public.community_volunteer_team_members to authenticated;
grant select, insert, update, delete on public.community_volunteer_recognition to authenticated;
