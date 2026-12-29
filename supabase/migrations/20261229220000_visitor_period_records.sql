-- Visitor records for Tacoma Nights Mission Control.
-- All reporting periods use America/Los_Angeles and unique browser visitor IDs.
-- The currently signed-in staff member is excluded from results.
create or replace function public.tn_get_visitor_period_records()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_today date := (now() at time zone 'America/Los_Angeles')::date;
  v_week date;
  v_month date;
  v_year date;
  v_result jsonb;
begin
  if auth.uid() is null or not coalesce(public.tn_is_staff(),false) then
    raise exception 'Production staff access required';
  end if;

  v_week := date_trunc('week',v_today::timestamp)::date;
  v_month := date_trunc('month',v_today::timestamp)::date;
  v_year := date_trunc('year',v_today::timestamp)::date;

  with base as (
    select visitor_id,(viewed_at at time zone 'America/Los_Angeles') as local_time
    from public.tn_site_page_views
    where member_id is distinct from auth.uid()
  ),
  daily as (
    select local_time::date as period_start,count(distinct visitor_id)::integer as visitors
    from base group by 1
  ),
  weekly as (
    select date_trunc('week',local_time)::date as period_start,count(distinct visitor_id)::integer as visitors
    from base group by 1
  ),
  monthly as (
    select date_trunc('month',local_time)::date as period_start,count(distinct visitor_id)::integer as visitors
    from base group by 1
  ),
  yearly as (
    select date_trunc('year',local_time)::date as period_start,count(distinct visitor_id)::integer as visitors
    from base group by 1
  )
  select jsonb_build_object(
    'timezone','America/Los_Angeles',
    'current',jsonb_build_object(
      'day',(select count(distinct visitor_id)::integer from base where local_time::date=v_today),
      'week',(select count(distinct visitor_id)::integer from base where local_time::date>=v_week and local_time::date<v_week+7),
      'month',(select count(distinct visitor_id)::integer from base where local_time::date>=v_month and local_time::date<(v_month+interval '1 month')::date),
      'year',(select count(distinct visitor_id)::integer from base where local_time::date>=v_year and local_time::date<(v_year+interval '1 year')::date)
    ),
    'records',jsonb_build_object(
      'day',(select jsonb_build_object('visitors',visitors,'period_start',period_start,'period_end',period_start) from daily order by visitors desc,period_start asc limit 1),
      'week',(select jsonb_build_object('visitors',visitors,'period_start',period_start,'period_end',period_start+6) from weekly order by visitors desc,period_start asc limit 1),
      'month',(select jsonb_build_object('visitors',visitors,'period_start',period_start,'period_end',(period_start+interval '1 month - 1 day')::date) from monthly order by visitors desc,period_start asc limit 1),
      'year',(select jsonb_build_object('visitors',visitors,'period_start',period_start,'period_end',(period_start+interval '1 year - 1 day')::date) from yearly order by visitors desc,period_start asc limit 1)
    )
  ) into v_result;

  return v_result;
end;
$$;

revoke all on function public.tn_get_visitor_period_records() from public,anon;
grant execute on function public.tn_get_visitor_period_records() to authenticated;
