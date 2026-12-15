-- Tacoma Nights Mission Control: Automation Incident & Recovery Center
-- Apply after migrations 001–009. Review before applying; no automatic retries are performed.
create schema if not exists private;

create table if not exists private.tn_automation_incidents (
  id uuid primary key default gen_random_uuid(),
  source_key text not null unique,
  source_type text not null check (source_type in ('scheduler','manual')),
  source_job_id bigint,
  source_run_started_at timestamptz,
  source_status text,
  title text not null check (length(title) between 3 and 180),
  description text not null default '' check (length(description) <= 5000),
  severity text not null default 'medium' check (severity in ('low','medium','high','critical')),
  status text not null default 'open' check (status in ('open','acknowledged','investigating','mitigating','resolved','closed','reopened')),
  assigned_to uuid references public.tn_team_members(id) on delete set null,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  resolved_at timestamptz,
  closed_at timestamptz
);
create index if not exists tn_automation_incidents_status_idx on private.tn_automation_incidents(status, severity, updated_at desc);
create index if not exists tn_automation_incidents_assignee_idx on private.tn_automation_incidents(assigned_to, status);
create index if not exists tn_automation_incidents_created_idx on private.tn_automation_incidents(created_at desc);

create table if not exists private.tn_automation_incident_events (
  id bigint generated always as identity primary key,
  incident_id uuid not null references private.tn_automation_incidents(id) on delete cascade,
  actor_user_id uuid references auth.users(id) on delete set null,
  event_type text not null check (event_type in ('created','status_changed','assigned','note')),
  from_status text,
  to_status text,
  assigned_to uuid references public.tn_team_members(id) on delete set null,
  note text check (note is null or length(note) <= 4000),
  created_at timestamptz not null default now()
);
create index if not exists tn_automation_incident_events_timeline_idx on private.tn_automation_incident_events(incident_id, created_at);

alter table private.tn_automation_incidents enable row level security;
alter table private.tn_automation_incident_events enable row level security;
revoke all on private.tn_automation_incidents, private.tn_automation_incident_events from public, anon, authenticated;
revoke all on schema private from public, anon, authenticated;
grant usage on schema private to postgres;

create or replace function public.tn_list_automation_incidents()
returns jsonb
language plpgsql
security definer
set search_path = ''
set row_security = off
as $fn$
declare v_incidents jsonb; v_assignees jsonb;
begin
  if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','community_manager']) then
    raise exception 'Not authorized to view automation incidents' using errcode='42501';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'id',i.id,'source_key',i.source_key,'source_type',i.source_type,'source_job_id',i.source_job_id,
    'source_run_started_at',i.source_run_started_at,'source_status',i.source_status,
    'title',i.title,'description',i.description,'severity',i.severity,'status',i.status,
    'assigned_to',i.assigned_to,'assignee_name',m.display_name,'created_at',i.created_at,
    'updated_at',i.updated_at,'resolved_at',i.resolved_at,'closed_at',i.closed_at,
    'timeline',coalesce((select jsonb_agg(jsonb_build_object(
      'event_type',e.event_type,'from_status',e.from_status,'to_status',e.to_status,
      'assigned_to',e.assigned_to,'note',e.note,'created_at',e.created_at,
      'actor_name',actor.display_name
    ) order by e.created_at desc) from private.tn_automation_incident_events e
      left join public.tn_team_members actor on actor.user_id=e.actor_user_id
      where e.incident_id=i.id),'[]'::jsonb)
  ) order by case i.severity when 'critical' then 1 when 'high' then 2 when 'medium' then 3 else 4 end,
    i.updated_at desc),'[]'::jsonb)
  into v_incidents
  from private.tn_automation_incidents i
  left join public.tn_team_members m on m.id=i.assigned_to;
  select coalesce(jsonb_agg(jsonb_build_object('id',id,'display_name',display_name,'role',role) order by display_name),'[]'::jsonb)
  into v_assignees from public.tn_team_members where status='active';
  return jsonb_build_object('incidents',v_incidents,'assignees',v_assignees,'checked_at',now());
end;
$fn$;

create or replace function public.tn_create_automation_incident(
  p_source_key text,
  p_title text,
  p_severity text default 'medium',
  p_description text default '',
  p_source_type text default 'manual',
  p_source_job_id bigint default null,
  p_source_run_started_at timestamptz default null,
  p_source_status text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
set row_security = off
as $fn$
declare v_id uuid; v_new boolean := false; v_key text;
begin
  if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','community_manager']) then
    raise exception 'Not authorized to create automation incidents' using errcode='42501';
  end if;
  if p_source_type not in ('scheduler','manual') or p_severity not in ('low','medium','high','critical')
    or p_title is null or length(trim(p_title)) not between 3 and 180
    or length(coalesce(p_description,'')) > 5000 then
    raise exception 'Invalid incident details' using errcode='22023';
  end if;
  if p_source_type='scheduler' and (p_source_key is null or length(p_source_key)>240 or p_source_run_started_at is null or p_source_status='succeeded') then
    raise exception 'Scheduler incidents require a failed run reference' using errcode='22023';
  end if;
  v_key := coalesce(nullif(trim(p_source_key),''),'manual:'||gen_random_uuid()::text);
  insert into private.tn_automation_incidents(source_key,source_type,source_job_id,source_run_started_at,source_status,title,description,severity,created_by)
  values(v_key,p_source_type,p_source_job_id,p_source_run_started_at,p_source_status,trim(p_title),coalesce(p_description,''),p_severity,auth.uid())
  on conflict(source_key) do nothing returning id into v_id;
  if v_id is not null then v_new:=true;
  else select id into v_id from private.tn_automation_incidents where source_key=v_key; end if;
  if v_new then
    insert into private.tn_automation_incident_events(incident_id,actor_user_id,event_type,note)
    values(v_id,auth.uid(),'created','Incident recorded.');
  end if;
  return v_id;
end;
$fn$;

create or replace function public.tn_update_automation_incident(
  p_incident_id uuid,
  p_status text default null,
  p_assigned_to uuid default null,
  p_note text default null
)
returns boolean
language plpgsql
security definer
set search_path = ''
set row_security = off
as $fn$
declare v_old private.tn_automation_incidents%rowtype; v_new_status text;
begin
  if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','community_manager']) then
    raise exception 'Not authorized to update automation incidents' using errcode='42501';
  end if;
  if p_status is not null and p_status not in ('open','acknowledged','investigating','mitigating','resolved','closed','reopened') then
    raise exception 'Invalid incident status' using errcode='22023';
  end if;
  if p_note is not null and length(p_note)>4000 then raise exception 'Note is too long' using errcode='22023'; end if;
  if p_assigned_to is not null and not exists(select 1 from public.tn_team_members where id=p_assigned_to and status='active') then
    raise exception 'Assignee must be an active team member' using errcode='22023';
  end if;
  select * into v_old from private.tn_automation_incidents where id=p_incident_id for update;
  if not found then raise exception 'Incident not found' using errcode='P0002'; end if;
  v_new_status:=coalesce(p_status,v_old.status);
  update private.tn_automation_incidents set
    status=v_new_status,
    assigned_to=case when p_assigned_to is not null then p_assigned_to else assigned_to end,
    updated_at=now(),
    resolved_at=case when v_new_status='resolved' then coalesce(resolved_at,now()) when v_new_status='reopened' then null else resolved_at end,
    closed_at=case when v_new_status='closed' then coalesce(closed_at,now()) when v_new_status='reopened' then null else closed_at end
  where id=p_incident_id;
  if p_status is not null and p_status is distinct from v_old.status then
    insert into private.tn_automation_incident_events(incident_id,actor_user_id,event_type,from_status,to_status)
    values(p_incident_id,auth.uid(),'status_changed',v_old.status,p_status);
  end if;
  if p_assigned_to is not null and p_assigned_to is distinct from v_old.assigned_to then
    insert into private.tn_automation_incident_events(incident_id,actor_user_id,event_type,assigned_to)
    values(p_incident_id,auth.uid(),'assigned',p_assigned_to);
  end if;
  if nullif(trim(coalesce(p_note,'')),'') is not null then
    insert into private.tn_automation_incident_events(incident_id,actor_user_id,event_type,note)
    values(p_incident_id,auth.uid(),'note',trim(p_note));
  end if;
  return true;
end;
$fn$;

revoke all on function public.tn_list_automation_incidents() from public,anon;
revoke all on function public.tn_create_automation_incident(text,text,text,text,text,bigint,timestamptz,text) from public,anon;
revoke all on function public.tn_update_automation_incident(uuid,text,uuid,text) from public,anon;
grant execute on function public.tn_list_automation_incidents() to authenticated;
grant execute on function public.tn_create_automation_incident(text,text,text,text,text,bigint,timestamptz,text) to authenticated;
grant execute on function public.tn_update_automation_incident(uuid,text,uuid,text) to authenticated;
