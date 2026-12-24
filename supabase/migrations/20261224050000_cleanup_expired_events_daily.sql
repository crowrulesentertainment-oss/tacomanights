-- Automatically remove expired Tacoma Nights Events Discovery listings.
-- The Pacific local date is used so events remain visible through their final local day.

create schema if not exists private;

create or replace function private.tn_cleanup_expired_events()
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_today date := (now() at time zone 'America/Los_Angeles')::date;
  v_public_deleted integer := 0;
  v_submissions_deleted integer := 0;
  v_candidates_deleted integer := 0;
begin
  delete from public.tn_public_events
  where coalesce(end_date, start_date) < v_today;
  get diagnostics v_public_deleted = row_count;

  delete from public.tn_event_submissions
  where coalesce(end_date, start_date) < v_today;
  get diagnostics v_submissions_deleted = row_count;

  delete from public.tn_event_import_candidates
  where start_date is not null
    and coalesce(end_date, start_date) < v_today;
  get diagnostics v_candidates_deleted = row_count;

  return jsonb_build_object(
    'expired_before_pacific_date', v_today,
    'public_events_deleted', v_public_deleted,
    'submissions_deleted', v_submissions_deleted,
    'import_candidates_deleted', v_candidates_deleted
  );
end;
$$;

revoke all on function private.tn_cleanup_expired_events() from public, anon, authenticated;

-- Run daily at 08:00 UTC (00:00 PST / 01:00 PDT).
-- The function itself always calculates the America/Los_Angeles calendar date.
select cron.schedule(
  'tn-daily-expired-event-cleanup',
  '0 8 * * *',
  'select private.tn_cleanup_expired_events();'
)
where not exists (
  select 1 from cron.job where jobname = 'tn-daily-expired-event-cleanup'
);
