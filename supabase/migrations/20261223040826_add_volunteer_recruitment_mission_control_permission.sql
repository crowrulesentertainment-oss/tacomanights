-- Add Volunteer Recruitment Manager to the supported Mission Control page permissions.
alter table public.tn_mc_role_pages
 drop constraint if exists tn_mc_role_pages_page_key_check;
alter table public.tn_mc_role_pages
 add constraint tn_mc_role_pages_page_key_check
 check (page_key = any (array[
  'overview','announcements','awards','shows','segments','episodes','media_library',
  'calendar','event_discovery','volunteer_recruitment','contributors','submissions',
  'community','partners','homepage','sections','newsroom','ticker','contact',
  'approvals','forecast_desk','tools','settings'
 ]::text[]));
