-- Fix the page analytics reset for SQL gateways that require an explicit WHERE clause.
-- The predicate is intentionally true for every row: this remains a full reset,
-- protected by the Main Administrator check inside the function.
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

  delete from public.tn_site_page_views
  where true;
  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$$;

revoke all on function public.tn_reset_page_analytics() from public, anon;
grant execute on function public.tn_reset_page_analytics() to authenticated;
