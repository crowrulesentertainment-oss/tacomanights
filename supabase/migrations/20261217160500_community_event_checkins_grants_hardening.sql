revoke all on table public.community_event_checkins from public, anon, authenticated;
grant select, insert, delete on table public.community_event_checkins to authenticated;
grant all on table public.community_event_checkins to service_role;