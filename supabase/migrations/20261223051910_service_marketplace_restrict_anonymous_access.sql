-- Ensure private marketplace tables are not accessible to anonymous API clients.
revoke all on table
  public.marketplace_volunteer_profiles,
  public.marketplace_bookmarks,
  public.marketplace_saved_searches,
  public.marketplace_match_alerts,
  public.regional_need_responses
from anon, public;

grant select,insert,update on public.marketplace_volunteer_profiles to authenticated;
grant select,insert,delete on public.marketplace_bookmarks to authenticated;
grant select,insert,update,delete on public.marketplace_saved_searches to authenticated;
grant select,insert,delete on public.marketplace_match_alerts to authenticated;
grant select,insert,update(status) on public.regional_need_responses to authenticated;

create index if not exists marketplace_match_alerts_search_idx
  on public.marketplace_match_alerts(search_id);