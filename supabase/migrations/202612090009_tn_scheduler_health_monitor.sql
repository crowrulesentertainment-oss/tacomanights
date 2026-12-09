-- Tacoma Nights Scheduler Health & Automation Monitor
-- Apply after migrations 001–008. Uses Supabase Cron's native run history.
-- Manager-only read API; no browser access to cron schema or private delivery ledger.

create or replace function private.tn_run_reminder_engine()
returns integer
language plpgsql
security definer
set search_path = public, private, auth, pg_catalog
set row_security = off
as $fn$
declare
  v_delivered integer;
begin
  v_delivered := private.tn_process_scheduled_reminders();
  return v_delivered;
end;
$fn$;

revoke all on function private.tn_run_reminder_engine() from public, anon, authenticated;
grant usage on schema private to postgres;
grant execute on function private.tn_run_reminder_engine() to postgres;

-- Re-scheduling by the same case-sensitive name updates the existing job.
-- Supabase documents cron.schedule() as the supported way to replace a job.
select cron.schedule(
  'tn-automated-reminder-engine',
  '*/15 * * * *',
  'select private.tn_run_reminder_engine();'
);

create or replace function public.tn_get_scheduler_health()
returns jsonb
language plpgsql
security definer
set search_path = public, private, auth, cron, pg_catalog
set row_security = off
as $fn$
declare
  v_job record;
  v_latest record;
  v_recent jsonb;
  v_last_success timestamptz;
  v_runs_24h integer := 0;
  v_failures_24h integer := 0;
  v_deliveries_24h integer := 0;
  v_deliveries_total bigint := 0;
  v_settings jsonb;
begin
  if auth.uid() is null or not public.tn_has_role(array[
    'network_admin','executive_director','managing_producer','show_producer','community_manager'
  ]) then
    raise exception 'Not authorized to view scheduler health' using errcode = '42501';
  end if;

  select jobid,schedule,command,active,username
    into v_job
  from cron.job
  where jobname = 'tn-automated-reminder-engine'
  order by jobid desc
  limit 1;

  if found then
    select start_time,end_time,status,return_message,
      round(extract(epoch from (end_time-start_time))*1000)::bigint as duration_ms
      into v_latest
    from cron.job_run_details
    where jobid = v_job.jobid
    order by start_time desc
    limit 1;

    select coalesce(jsonb_agg(jsonb_build_object(
      'started_at',q.start_time,
      'finished_at',q.end_time,
      'status',q.status,
      'message',left(q.return_message,500),
      'duration_ms',q.duration_ms
    ) order by q.start_time desc),'[]'::jsonb)
      into v_recent
    from (
      select start_time,end_time,status,return_message,
        round(extract(epoch from (end_time-start_time))*1000)::bigint as duration_ms
      from cron.job_run_details
      where jobid = v_job.jobid
      order by start_time desc
      limit 12
    ) q;

    select count(*)::integer,
      count(*) filter (where status <> 'succeeded')::integer,
      max(start_time) filter (where status = 'succeeded')
      into v_runs_24h,v_failures_24h,v_last_success
    from cron.job_run_details
    where jobid = v_job.jobid
      and start_time >= now() - interval '24 hours';
  else
    v_recent := '[]'::jsonb;
  end if;

  select count(*) filter (where delivered_at >= now()-interval '24 hours')::integer,
    count(*)::bigint
    into v_deliveries_24h,v_deliveries_total
  from private.tn_reminder_deliveries;

  select to_jsonb(s) - 'updated_by'
    into v_settings
  from public.tn_reminder_settings s
  where singleton = true;

  return jsonb_build_object(
    'checked_at',now(),
    'job_found',v_job.jobid is not null,
    'job_active',coalesce(v_job.active,false),
    'job_id',v_job.jobid,
    'schedule',v_job.schedule,
    'command',v_job.command,
    'database_role',v_job.username,
    'latest_run',case when v_latest.start_time is null then null else jsonb_build_object(
      'started_at',v_latest.start_time,
      'finished_at',v_latest.end_time,
      'status',v_latest.status,
      'message',left(v_latest.return_message,1000),
      'duration_ms',v_latest.duration_ms
    ) end,
    'last_success_at',v_last_success,
    'runs_24h',v_runs_24h,
    'failures_24h',v_failures_24h,
    'deliveries_24h',v_deliveries_24h,
    'deliveries_total',v_deliveries_total,
    'reminder_settings',coalesce(v_settings,'{}'::jsonb),
    'recent_runs',v_recent
  );
end;
$fn$;

revoke all on function public.tn_get_scheduler_health() from public,anon;
grant execute on function public.tn_get_scheduler_health() to authenticated;

-- Keep the native pg_cron history bounded to 90 days for this engine only.
-- The cleanup job removes both this engine's and its own older history rows.
select cron.schedule(
  'tn-reminder-history-retention',
  '30 4 * * 0',
  $cleanup$
    delete from cron.job_run_details
    where jobid in (
      select jobid from cron.job
      where jobname in ('tn-automated-reminder-engine','tn-reminder-history-retention')
    )
    and end_time < now() - interval '90 days';
  $cleanup$
);
