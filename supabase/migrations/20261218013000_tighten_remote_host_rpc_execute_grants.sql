revoke all on function public.tn_request_remote_host_account(text) from public, anon;
grant execute on function public.tn_request_remote_host_account(text) to authenticated;

revoke all on function public.tn_is_site_admin() from public, anon;
revoke all on function public.tn_is_staff() from public, anon;
revoke all on function public.tn_is_admin() from public, anon;
grant execute on function public.tn_is_site_admin() to authenticated;
grant execute on function public.tn_is_staff() to authenticated;
grant execute on function public.tn_is_admin() to authenticated;
