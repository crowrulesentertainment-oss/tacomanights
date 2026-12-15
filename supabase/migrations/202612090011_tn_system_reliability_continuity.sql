-- Tacoma Nights Mission Control: System Reliability & Continuity Command Center
-- Apply after migrations 001–010. Initial service states are UNKNOWN until verified by an operator.
create schema if not exists private;

create table if not exists private.tn_service_components (
  id text primary key,
  name text not null,
  category text not null check (category in ('hosting','database','identity','automation','communications','media','operations','external')),
  description text not null,
  criticality text not null check (criticality in ('critical','high','medium','low')),
  status text not null default 'unknown' check (status in ('unknown','healthy','degraded','outage','maintenance')),
  status_note text not null default '',
  owner_role text not null,
  rto_minutes integer not null default 240 check (rto_minutes between 1 and 10080),
  rpo_minutes integer not null default 60 check (rpo_minutes between 0 and 10080),
  review_interval_hours integer not null default 168 check (review_interval_hours between 1 and 8760),
  last_reviewed_at timestamptz,
  updated_at timestamptz not null default now()
);
create table if not exists private.tn_service_dependencies (
  upstream_id text not null references private.tn_service_components(id) on delete cascade,
  downstream_id text not null references private.tn_service_components(id) on delete cascade,
  dependency_type text not null default 'required' check (dependency_type in ('required','degraded_without','optional')),
  description text not null default '',
  primary key(upstream_id,downstream_id),
  check(upstream_id<>downstream_id)
);
create table if not exists private.tn_continuity_playbooks (
  id bigint generated always as identity primary key,
  component_id text not null references private.tn_service_components(id) on delete cascade,
  title text not null,
  trigger_condition text not null,
  steps text not null,
  owner_role text not null,
  last_tested_at timestamptz,
  review_due_at timestamptz,
  updated_at timestamptz not null default now(),
  unique(component_id,title)
);
create table if not exists private.tn_service_check_history (
  id bigint generated always as identity primary key,
  component_id text not null references private.tn_service_components(id) on delete cascade,
  status text not null check (status in ('unknown','healthy','degraded','outage','maintenance')),
  note text not null default '',
  actor_user_id uuid references auth.users(id) on delete set null,
  checked_at timestamptz not null default now()
);
create index if not exists tn_service_checks_component_time_idx on private.tn_service_check_history(component_id,checked_at desc);
create index if not exists tn_playbooks_review_due_idx on private.tn_continuity_playbooks(review_due_at);

alter table private.tn_service_components enable row level security;
alter table private.tn_service_dependencies enable row level security;
alter table private.tn_continuity_playbooks enable row level security;
alter table private.tn_service_check_history enable row level security;
revoke all on private.tn_service_components,private.tn_service_dependencies,private.tn_continuity_playbooks,private.tn_service_check_history from public,anon,authenticated;
revoke all on schema private from public,anon,authenticated;
grant usage on schema private to postgres;

insert into private.tn_service_components(id,name,category,description,criticality,owner_role,rto_minutes,rpo_minutes,review_interval_hours)
values
('github-pages','GitHub Pages','hosting','Public Tacoma Nights website and Mission Control static asset delivery.','high','network_admin',240,1440,168),
('supabase-auth','Supabase Auth','identity','Team sign-in, session identity and authenticated access.','critical','network_admin',60,15,24),
('supabase-db','Supabase Postgres','database','Mission Control records, permissions, schedules, notifications and operational history.','critical','network_admin',60,15,24),
('pg-cron','Supabase pg_cron','automation','Scheduled reminder processing and recurring database jobs.','high','managing_producer',240,60,24),
('notification-engine','Notification Engine','communications','In-app notifications, reminder generation and recipient preferences.','high','managing_producer',240,60,24),
('communication-center','Communication Center','communications','Private contributor conversations, group and episode threads.','medium','community_manager',480,60,168),
('recording-workflow','Recording & Production Workflow','operations','Session scheduling, contributor coordination and episode production handoffs.','high','managing_producer',480,60,168),
('youtube-broadcast','YouTube Broadcast & Archive','media','Live stream destination, replay archive and published video availability.','high','broadcast_operator',240,1440,168),
('obs-bridge','OBS / Streamlabs Local Bridge','operations','Local broadcast control bridge used by the production workstation.','medium','broadcast_operator',240,0,168)
on conflict(id) do nothing;

insert into private.tn_service_dependencies(upstream_id,downstream_id,dependency_type,description) values
('github-pages','supabase-auth','required','Mission Control sign-in depends on the configured public Supabase client and Auth endpoint.'),
('supabase-auth','supabase-db','required','Authenticated Mission Control records rely on Postgres authorization and RLS.'),
('supabase-db','pg-cron','degraded_without','Scheduled reminder processing requires database scheduler support.'),
('supabase-db','notification-engine','required','Notification preferences and generated in-app alerts are stored in Postgres.'),
('notification-engine','communication-center','degraded_without','Message notifications depend on the notification engine; the conversation records remain a separate database feature.'),
('supabase-db','recording-workflow','required','Recording sessions and production assignments are stored in Postgres.'),
('obs-bridge','youtube-broadcast','degraded_without','The local production bridge supports the operator workflow; YouTube availability is an external dependency.')
on conflict(upstream_id,downstream_id) do nothing;

insert into private.tn_continuity_playbooks(component_id,title,trigger_condition,steps,owner_role,review_due_at) values
('github-pages','Public site unavailable','The public website or Mission Control assets fail to load from the expected Pages URL.','1. Confirm the outage from a second network/device.\n2. Check GitHub Actions and Pages deployment status.\n3. Identify the last known-good commit.\n4. Revert or redeploy only after reviewing the change.\n5. Verify homepage, navigation and critical studio pages.','network_admin',now()+interval '90 days'),
('supabase-auth','Team sign-in disruption','Authorized team members cannot establish or refresh sessions.','1. Confirm Supabase project Auth status and provider availability.\n2. Check browser console and Auth logs.\n3. Do not disable RLS or bypass authentication.\n4. Restore the last known-good Auth configuration.\n5. Verify an authorized account can sign in and an unauthorized account remains blocked.','network_admin',now()+interval '90 days'),
('supabase-db','Database unavailable or degraded','Mission Control database requests time out, fail, or return unexpected authorization errors.','1. Confirm project health and database connectivity.\n2. Capture failing request, timestamp and affected workflow.\n3. Avoid destructive schema changes during incident response.\n4. Review recent migrations and backups before restoration.\n5. Validate RLS, core reads and writes after recovery.','network_admin',now()+interval '90 days'),
('pg-cron','Reminder scheduler failure','Reminder engine is missing, inactive, or has repeated unsuccessful executions.','1. Open Scheduler Health Monitor and capture the failed run.\n2. Check whether migrations 008–009 are installed.\n3. Inspect cron run details and database errors.\n4. Check reminder processor idempotency before any manual replay.\n5. Confirm expected reminder delivery records and no duplicate notifications.','managing_producer',now()+interval '90 days'),
('youtube-broadcast','Live broadcast unavailable','The planned live stream cannot be reached or the archive is not being recorded.','1. Confirm YouTube Studio stream health and destination.\n2. Confirm OBS/Streamlabs output and network connectivity.\n3. Use the approved standby scene/message when appropriate.\n4. Communicate schedule changes through approved channels.\n5. Confirm replay/archive availability after the event.','broadcast_operator',now()+interval '90 days'),
('obs-bridge','Local broadcast bridge unavailable','The local control bridge at 127.0.0.1:8787 does not respond on the production workstation.','1. Confirm the production workstation is online.\n2. Check whether the bridge process is running.\n3. Review local logs and port availability.\n4. Restart only the bridge process using the documented operator procedure.\n5. Test the safe fallback scene before resuming broadcast.','broadcast_operator',now()+interval '90 days')
on conflict(component_id,title) do nothing;

create or replace function public.tn_get_reliability_overview()
returns jsonb language plpgsql security definer
set search_path='' set row_security=off
as $fn$
declare v_components jsonb; v_edges jsonb; v_playbooks jsonb; v_checks jsonb;
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','broadcast_operator','community_manager']) then
   raise exception 'Not authorized to view reliability command center' using errcode='42501';
 end if;
 select coalesce(jsonb_agg(jsonb_build_object(
   'id',c.id,'name',c.name,'category',c.category,'description',c.description,'criticality',c.criticality,
   'status',c.status,'status_note',c.status_note,'owner_role',c.owner_role,'rto_minutes',c.rto_minutes,
   'rpo_minutes',c.rpo_minutes,'review_interval_hours',c.review_interval_hours,'last_reviewed_at',c.last_reviewed_at,
   'updated_at',c.updated_at,
   'review_overdue',c.last_reviewed_at is null or c.last_reviewed_at < now()-(c.review_interval_hours||' hours')::interval,
   'latest_check',(select jsonb_build_object('status',h.status,'note',h.note,'checked_at',h.checked_at)
     from private.tn_service_check_history h where h.component_id=c.id order by h.checked_at desc limit 1)
 ) order by case c.criticality when 'critical' then 1 when 'high' then 2 when 'medium' then 3 else 4 end,c.name),'[]'::jsonb)
 into v_components from private.tn_service_components c;
 select coalesce(jsonb_agg(jsonb_build_object('upstream_id',upstream_id,'downstream_id',downstream_id,'dependency_type',dependency_type,'description',description)),'[]'::jsonb)
 into v_edges from private.tn_service_dependencies;
 select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'component_id',p.component_id,'component_name',c.name,'title',p.title,'trigger_condition',p.trigger_condition,'steps',p.steps,'owner_role',p.owner_role,'last_tested_at',p.last_tested_at,'review_due_at',p.review_due_at,'updated_at',p.updated_at) order by p.review_due_at nulls first),'[]'::jsonb)
 into v_playbooks from private.tn_continuity_playbooks p join private.tn_service_components c on c.id=p.component_id;
 select coalesce(jsonb_agg(jsonb_build_object('id',h.id,'component_id',h.component_id,'component_name',c.name,'status',h.status,'note',h.note,'checked_at',h.checked_at) order by h.checked_at desc),'[]'::jsonb)
 into v_checks from (select * from private.tn_service_check_history order by checked_at desc limit 30) h join private.tn_service_components c on c.id=h.component_id;
 return jsonb_build_object('components',v_components,'dependencies',v_edges,'playbooks',v_playbooks,'recent_checks',v_checks,'checked_at',now());
end;
$fn$;

create or replace function public.tn_record_service_check(p_component_id text,p_status text,p_note text default '')
returns bigint language plpgsql security definer
set search_path='' set row_security=off
as $fn$
declare v_id bigint;
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','broadcast_operator','community_manager']) then
  raise exception 'Not authorized to update service status' using errcode='42501';
 end if;
 if p_status not in ('unknown','healthy','degraded','outage','maintenance') or length(coalesce(p_note,''))>2000 then
  raise exception 'Invalid service check' using errcode='22023';
 end if;
 update private.tn_service_components set status=p_status,status_note=coalesce(p_note,''),last_reviewed_at=now(),updated_at=now()
 where id=p_component_id;
 if not found then raise exception 'Service component not found' using errcode='P0002'; end if;
 insert into private.tn_service_check_history(component_id,status,note,actor_user_id)
 values(p_component_id,p_status,coalesce(p_note,''),auth.uid()) returning id into v_id;
 return v_id;
end;
$fn$;

create or replace function public.tn_update_continuity_playbook(p_playbook_id bigint,p_steps text,p_trigger_condition text,p_review_due_at timestamptz default null)
returns boolean language plpgsql security definer
set search_path='' set row_security=off
as $fn$
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer']) then
  raise exception 'Not authorized to update continuity playbooks' using errcode='42501';
 end if;
 if length(trim(coalesce(p_steps,'')))<10 or length(p_steps)>10000 or length(trim(coalesce(p_trigger_condition,'')))<5 or length(p_trigger_condition)>1000 then
  raise exception 'Playbook content is invalid' using errcode='22023';
 end if;
 update private.tn_continuity_playbooks set steps=p_steps,trigger_condition=p_trigger_condition,
 review_due_at=coalesce(p_review_due_at,review_due_at),updated_at=now()
 where id=p_playbook_id;
 if not found then raise exception 'Continuity playbook not found' using errcode='P0002'; end if;
 return true;
end;
$fn$;

revoke all on function public.tn_get_reliability_overview() from public,anon;
revoke all on function public.tn_record_service_check(text,text,text) from public,anon;
revoke all on function public.tn_update_continuity_playbook(bigint,text,text,timestamptz) from public,anon;
grant execute on function public.tn_get_reliability_overview() to authenticated;
grant execute on function public.tn_record_service_check(text,text,text) to authenticated;
grant execute on function public.tn_update_continuity_playbook(bigint,text,text,timestamptz) to authenticated;
