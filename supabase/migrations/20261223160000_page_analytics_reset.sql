-- Allow only the Main Administrator to clear page-performance history.
-- Page views are privacy-minimal aggregate analytics; this reset permanently removes all recorded rows.
create or replace function public.tn_reset_page_analytics()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_deleted integer;
begin
  if auth.uid() is null or not coalesce(public.tn_is_admin(), false) then
    raise exception 'Main Administrator access required';
  end if;

  delete from public.tn_site_page_views;
  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$$;

revoke all on function public.tn_reset_page_analytics() from public, anon;
grant execute on function public.tn_reset_page_analytics() to authenticated;
