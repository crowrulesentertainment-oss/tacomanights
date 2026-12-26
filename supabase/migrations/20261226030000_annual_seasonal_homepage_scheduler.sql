-- Tacoma Nights annual seasonal homepage automation.
-- The public site still reads tn_homepage_sections.is_enabled. This scheduler only
-- manages rows whose annual_schedule_enabled flag is explicitly enabled.
alter table public.tn_homepage_sections
  add column if not exists annual_schedule_enabled boolean not null default false,
  add column if not exists annual_start_mmdd text,
  add column if not exists annual_end_mmdd text,
  add column if not exists annual_timezone text not null default 'America/Los_Angeles',
  add column if not exists annual_last_evaluated_at timestamptz;

alter table public.tn_homepage_sections
  drop constraint if exists tn_homepage_sections_annual_start_mmdd_check,
  drop constraint if exists tn_homepage_sections_annual_end_mmdd_check;

alter table public.tn_homepage_sections
  add constraint tn_homepage_sections_annual_start_mmdd_check
    check (annual_start_mmdd is null or annual_start_mmdd ~ '^(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])$'),
  add constraint tn_homepage_sections_annual_end_mmdd_check
    check (annual_end_mmdd is null or annual_end_mmdd ~ '^(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])$');

comment on column public.tn_homepage_sections.annual_schedule_enabled is
  'When true, Supabase Cron automatically controls is_enabled using the annual date window.';
comment on column public.tn_homepage_sections.annual_start_mmdd is
  'Annual activation date in MM-DD format, inclusive, evaluated in annual_timezone.';
comment on column public.tn_homepage_sections.annual_end_mmdd is
  'Annual deactivation date in MM-DD format, inclusive, evaluated in annual_timezone.';
comment on column public.tn_homepage_sections.annual_timezone is
  'IANA timezone used to evaluate the annual activation window.';

create or replace function public.tn_sync_annual_homepage_sections()
returns integer
language plpgsql
set search_path = public, pg_temp
as $$
declare
  item record;
  local_today date;
  today_mmdd text;
  should_be_enabled boolean;
  processed integer := 0;
begin
  for item in
    select id, annual_start_mmdd, annual_end_mmdd, annual_timezone
    from public.tn_homepage_sections
    where annual_schedule_enabled = true
      and annual_start_mmdd is not null
      and annual_end_mmdd is not null
  loop
    begin
      local_today := (now() at time zone coalesce(nullif(item.annual_timezone, ''), 'America/Los_Angeles'))::date;
    exception when others then
      local_today := (now() at time zone 'America/Los_Angeles')::date;
    end;

    today_mmdd := to_char(local_today, 'MM-DD');

    if item.annual_start_mmdd <= item.annual_end_mmdd then
      should_be_enabled := today_mmdd >= item.annual_start_mmdd
        and today_mmdd <= item.annual_end_mmdd;
    else
      -- Windows that cross New Year's Eve, e.g. Dec 26 through Jan 3.
      should_be_enabled := today_mmdd >= item.annual_start_mmdd
        or today_mmdd <= item.annual_end_mmdd;
    end if;

    update public.tn_homepage_sections
       set is_enabled = should_be_enabled,
           annual_last_evaluated_at = now(),
           updated_at = case
             when is_enabled is distinct from should_be_enabled then now()
             else updated_at
           end
     where id = item.id;

    processed := processed + 1;
  end loop;

  return processed;
end;
$$;

revoke all on function public.tn_sync_annual_homepage_sections() from public, anon, authenticated;
grant execute on function public.tn_sync_annual_homepage_sections() to postgres;

-- Configure annual windows for the reusable seasonal templates.
update public.tn_homepage_sections s
set annual_schedule_enabled = true,
    annual_start_mmdd = v.start_mmdd,
    annual_end_mmdd = v.end_mmdd,
    annual_timezone = 'America/Los_Angeles'
from (values
  ('christmas-greeting','12-01','12-25'),
  ('new-year-greeting','12-26','01-03'),
  ('valentines-greeting','02-01','02-15'),
  ('spring-greeting','03-20','04-30'),
  ('memorial-day-greeting','05-20','05-31'),
  ('summer-greeting','06-01','08-31'),
  ('independence-day-greeting','06-25','07-06'),
  ('back-to-school-greeting','08-15','09-10'),
  ('halloween-greeting','10-01','11-01'),
  ('thanksgiving-greeting','11-15','11-30')
) as v(section_key,start_mmdd,end_mmdd)
where s.section_key = v.section_key
  and s.layout = 'holiday';

-- Keep a single, named scheduler. Supabase Cron executes this in Postgres;
-- all date-window evaluation is explicitly Pacific, including daylight-saving time.
do $$
begin
  if exists (select 1 from cron.job where jobname = 'tn-annual-seasonal-homepage-sync') then
    perform cron.unschedule('tn-annual-seasonal-homepage-sync');
  end if;
  perform cron.schedule(
    'tn-annual-seasonal-homepage-sync',
    '*/15 * * * *',
    'select public.tn_sync_annual_homepage_sections();'
  );
end;
$$;

-- Apply the current season immediately rather than waiting for the first cron tick.
select public.tn_sync_annual_homepage_sections();
