revoke all on public.community_event_registration_details,public.community_event_personal_itinerary,public.community_event_feedback,public.community_event_program_items from anon,public;
grant select,insert,update on public.community_event_registration_details to authenticated;
grant select,insert,update,delete on public.community_event_personal_itinerary to authenticated;
grant select,insert,update on public.community_event_feedback to authenticated;
grant select,insert,update,delete on public.community_event_program_items to authenticated;