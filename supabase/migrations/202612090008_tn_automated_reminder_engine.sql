-- Tacoma Nights Automated Reminder & Scheduling Engine
-- Apply after migrations 001–007. Requires Supabase pg_cron (enabled below).
-- In-app reminders only; no email/SMS/push delivery.

alter table public.tn_notification_preferences
  add column if not exists timezone text not null default 'America/Los_Angeles';

create table if not exists public.tn_reminder_settings (
  singleton boolean primary key default true check (singleton),
  enabled boolean not null default true,
  task_reminder_hours integer[] not null default array[24,2],
  session_reminder_hours integer[] not null default array[24,2],
  overdue_first_after_hours integer not null default 24 check (overdue_first_after_hours between 1 and 720),
  overdue_repeat_hours integer not null default 24 check (overdue_repeat_hours between 1 and 720),
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now(),
  check (cardinality(task_reminder_hours) between 1 and 5),
  check (cardinality(session_reminder_hours) between 1 and 5)
);

insert into public.tn_reminder_settings(singleton)
values (true) on conflict (singleton) do nothing;

alter table public.tn_reminder_settings enable row level security;
drop policy if exists tn_reminder_settings_manager_read on public.tn_reminder_settings;
create policy tn_reminder_settings_manager_read on public.tn_reminder_settings
for select to authenticated using (
  public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','community_manager'])
);
drop policy if exists tn_reminder_settings_manager_update on public.tn_reminder_settings;
create policy tn_reminder_settings_manager_update on public.tn_reminder_settings
for update to authenticated
using (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','community_manager']))
with check (
  public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','community_manager'])
  and (updated_by is null or updated_by = auth.uid())
);
grant select, update on public.tn_reminder_settings to authenticated;

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table if not exists private.tn_reminder_deliveries (
  dedupe_key text primary key,
  recipient_user_id uuid not null references auth.users(id) on delete cascade,
  entity_type text not null check (entity_type in ('task','recording_session')),
  entity_id uuid not null,
  reminder_kind text not null,
  scheduled_for timestamptz not null,
  delivered_at timestamptz not null default now()
);
create index if not exists tn_reminder_deliveries_entity_idx
  on private.tn_reminder_deliveries(entity_type,entity_id,delivered_at desc);
revoke all on private.tn_reminder_deliveries from public, anon, authenticated;

create or replace function private.tn_quiet_hours_active(
  p_user_id uuid,
  p_at timestamptz
)
returns boolean
language plpgsql stable
set search_path = public, private, pg_catalog
as $fn$
declare v_enabled boolean; v_start time; v_end time; v_timezone text; v_local_time time;
begin
  select quiet_hours_enabled,quiet_hours_start,quiet_hours_end,timezone
    into v_enabled,v_start,v_end,v_timezone
  from public.tn_notification_preferences where user_id = p_user_id;
  if not coalesce(v_enabled,false) or v_start is null or v_end is null or v_start = v_end then return false; end if;
  begin
    v_local_time := timezone(coalesce(nullif(v_timezone,''),'America/Los_Angeles'),p_at)::time;
  exception when invalid_parameter_value then
    v_local_time := timezone('America/Los_Angeles',p_at)::time;
  end;
  if v_start < v_end then
    return v_local_time >= v_start and v_local_time < v_end;
  end if;
  return v_local_time >= v_start or v_local_time < v_end;
end;
$fn$;

create or replace function private.tn_try_deliver_reminder(
  p_dedupe_key text,
  p_user_id uuid,
  p_entity_type text,
  p_entity_id uuid,
  p_reminder_kind text,
  p_scheduled_for timestamptz,
  p_title text,
  p_body text,
  p_href text,
  p_category text,
  p_priority text default 'normal'
)
returns boolean
language plpgsql
set search_path = public, private, pg_catalog
as $fn$
declare v_key text;
begin
  if p_user_id is null or private.tn_quiet_hours_active(p_user_id,now()) then
    return false;
  end if;
  insert into private.tn_reminder_deliveries(
    dedupe_key,recipient_user_id,entity_type,entity_id,reminder_kind,scheduled_for
  ) values (
    p_dedupe_key,p_user_id,p_entity_type,p_entity_id,p_reminder_kind,p_scheduled_for
  )
  on conflict (dedupe_key) do nothing
  returning dedupe_key into v_key;
  if v_key is null then return false; end if;

  perform public.tn_emit_notification(
    p_user_id,p_title,p_body,p_href,p_category,p_priority,p_entity_type,p_entity_id
  );
  return true;
end;
$fn$;

create or replace function private.tn_process_scheduled_reminders()
returns integer
language plpgsql
security definer
set search_path = public, private, auth, pg_catalog
set row_security = off
as $fn$
declare
  v_settings public.tn_reminder_settings%rowtype;
  v_task record;
  v_session record;
  v_lead integer;
  v_cycle integer;
  v_sent integer := 0;
  v_key text;
  v_target timestamptz;
begin
  select * into v_settings from public.tn_reminder_settings where singleton = true;
  if not found or not v_settings.enabled then return 0; end if;

  -- Task due reminders: default 24 hours and 2 hours before the deadline.
  for v_task in
    select t.id,t.title,t.due_at,t.priority,tm.user_id
    from public.tn_production_tasks t
    join public.tn_team_members tm on tm.id = t.assigned_to and tm.status = 'active'
    where t.due_at is not null
      and t.due_at > now()
      and t.status not in ('complete','cancelled')
  loop
    -- If the scheduler was delayed or quiet hours overlapped a reminder, send
    -- only the nearest still-relevant reminder rather than a burst of stale alerts.
    select min(hours_before) into v_lead
    from unnest(v_settings.task_reminder_hours) as leads(hours_before)
    where v_task.due_at - make_interval(hours => hours_before) <= now()
      and not exists (
        select 1 from private.tn_reminder_deliveries d
        where d.dedupe_key = 'task:'||v_task.id::text||':user:'||v_task.user_id::text||
          ':due:'||extract(epoch from v_task.due_at)::bigint::text||':before:'||hours_before::text
      );
    if v_lead is not null then
      v_target := v_task.due_at - make_interval(hours => v_lead);
      v_key := 'task:'||v_task.id::text||':user:'||v_task.user_id::text||
        ':due:'||extract(epoch from v_task.due_at)::bigint::text||':before:'||v_lead::text;
      if private.tn_try_deliver_reminder(
        v_key,v_task.user_id,'task',v_task.id,'before_'||v_lead::text,
        v_target,'Task deadline approaching',
        v_task.title||' is due in approximately '||v_lead::text||' hours.',
        '/studio/contributor-home.html','deadline',
        case when v_task.priority in ('high','urgent') then v_task.priority else 'normal' end
      ) then v_sent := v_sent + 1; end if;
    end if;
  end loop;;

  -- Overdue tasks: first alert after the configured delay, then repeat at the configured interval.
  for v_task in
    select t.id,t.title,t.due_at,t.priority,tm.user_id
    from public.tn_production_tasks t
    join public.tn_team_members tm on tm.id = t.assigned_to and tm.status = 'active'
    where t.due_at is not null
      and t.due_at <= now() - make_interval(hours => v_settings.overdue_first_after_hours)
      and t.status not in ('complete','cancelled')
  loop
    v_cycle := floor(extract(epoch from (
      now() - v_task.due_at - make_interval(hours => v_settings.overdue_first_after_hours)
    )) / (v_settings.overdue_repeat_hours * 3600))::integer;
    v_target := v_task.due_at + make_interval(
      hours => v_settings.overdue_first_after_hours + (v_cycle * v_settings.overdue_repeat_hours)
    );
    v_key := 'task:'||v_task.id::text||':user:'||v_task.user_id::text||
      ':due:'||extract(epoch from v_task.due_at)::bigint::text||':overdue:'||v_cycle::text;
    if private.tn_try_deliver_reminder(
      v_key,v_task.user_id,'task',v_task.id,'overdue_'||v_cycle::text,
      v_target,'Production task overdue',
      v_task.title||' is overdue. Please update its status or coordinate a revised deadline.',
      '/studio/contributor-home.html','deadline',
      case when v_task.priority in ('high','urgent') then 'urgent' else 'high' end
    ) then v_sent := v_sent + 1; end if;
  end loop;

  -- Recording reminders go only to active, linked team members who are invited or confirmed.
  for v_session in
    select s.id,s.title,s.starts_at,rsp.team_member_id,tm.user_id
    from public.tn_recording_sessions s
    join public.tn_recording_session_participants rsp on rsp.session_id = s.id
    join public.tn_team_members tm on tm.id = rsp.team_member_id and tm.status = 'active'
    where s.starts_at > now()
      and s.status in ('planned','confirmed','rescheduled')
      and rsp.attendance_status in ('invited','confirmed')
  loop
    select min(hours_before) into v_lead
    from unnest(v_settings.session_reminder_hours) as leads(hours_before)
    where v_session.starts_at - make_interval(hours => hours_before) <= now()
      and not exists (
        select 1 from private.tn_reminder_deliveries d
        where d.dedupe_key = 'session:'||v_session.id::text||':member:'||v_session.team_member_id::text||
          ':user:'||v_session.user_id::text||':start:'||
          extract(epoch from v_session.starts_at)::bigint::text||':before:'||hours_before::text
      );
    if v_lead is not null then
      v_target := v_session.starts_at - make_interval(hours => v_lead);
      v_key := 'session:'||v_session.id::text||':member:'||v_session.team_member_id::text||
        ':user:'||v_session.user_id::text||':start:'||
        extract(epoch from v_session.starts_at)::bigint::text||':before:'||v_lead::text;
      if private.tn_try_deliver_reminder(
        v_key,v_session.user_id,'recording_session',v_session.id,'before_'||v_lead::text,
        v_target,'Recording session coming up',
        v_session.title||' starts in approximately '||v_lead::text||' hours.',
        '/studio/contributor-home.html','session','high'
      ) then v_sent := v_sent + 1; end if;
    end if;
  end loop;;

  return v_sent;
end;
$fn$;

revoke all on function private.tn_quiet_hours_active(uuid,timestamptz) from public,anon,authenticated;
revoke all on function private.tn_try_deliver_reminder(text,uuid,text,uuid,text,timestamptz,text,text,text,text,text) from public,anon,authenticated;
revoke all on function private.tn_process_scheduled_reminders() from public,anon,authenticated;
grant usage on schema private to postgres;
grant execute on function private.tn_process_scheduled_reminders() to postgres;

-- Supabase Cron is UTC-based. The engine evaluates due timestamps as absolute instants
-- and applies each recipient's own quiet-hours timezone before delivery.
create extension if not exists pg_cron with schema pg_catalog;
select cron.schedule(
  'tn-automated-reminder-engine',
  '*/15 * * * *',
  'select private.tn_process_scheduled_reminders();'
);
