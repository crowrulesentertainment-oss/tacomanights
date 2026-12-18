revoke all on public.tn_community_service_needs from anon,authenticated;
grant select on public.tn_community_service_needs to anon,authenticated;
grant insert,update on public.tn_community_service_needs to authenticated;
revoke all on public.tn_community_service_need_responses from anon,authenticated;
grant select,insert,update on public.tn_community_service_need_responses to authenticated;