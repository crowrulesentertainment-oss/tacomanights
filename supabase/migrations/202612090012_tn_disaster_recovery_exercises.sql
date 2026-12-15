-- Tacoma Nights Mission Control: Disaster Recovery Drills & Continuity Exercise Management
-- Apply after migrations 001–011. Exercises are operator-led; no destructive production tests are run.
create schema if not exists private;
create table if not exists private.tn_drill_templates (
 template_key text primary key,title text not null,scenario text not null,objectives text not null,
 exercise_type text not null check(exercise_type in('tabletop','functional','technical')),
 steps jsonb not null check(jsonb_typeof(steps)='array'),criticality text not null check(criticality in('critical','high','medium')),active boolean not null default true
);
create table if not exists private.tn_continuity_exercises (
 id bigint generated always as identity primary key,template_key text not null references private.tn_drill_templates(template_key),
 title text not null,exercise_type text not null check(exercise_type in('tabletop','functional','technical')),
 status text not null default 'planned' check(status in('planned','scheduled','in_progress','completed','cancelled')),
 planned_at timestamptz,facilitator_member_id uuid references public.tn_team_members(id) on delete set null,
 scope text not null default '',success_criteria text not null default '',after_action_summary text,lessons_learned text,corrective_actions text,
 started_at timestamptz,completed_at timestamptz,created_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(),updated_at timestamptz not null default now(),
 check(length(title) between 3 and 180),check(length(scope)<=4000),check(length(success_criteria)<=4000)
);
create table if not exists private.tn_exercise_step_results (
 id bigint generated always as identity primary key,exercise_id bigint not null references private.tn_continuity_exercises(id) on delete cascade,
 step_key text not null,result text not null check(result in('pass','fail','blocked','not_tested')),notes text not null default '',
 recorded_by uuid references auth.users(id) on delete set null,created_at timestamptz not null default now(),check(length(notes)<=4000)
);
create index if not exists tn_exercise_step_results_idx on private.tn_exercise_step_results(exercise_id,created_at desc);
create table if not exists private.tn_exercise_events (
 id bigint generated always as identity primary key,exercise_id bigint not null references private.tn_continuity_exercises(id) on delete cascade,
 event_type text not null,details jsonb not null default '{}'::jsonb,actor_user_id uuid references auth.users(id) on delete set null,created_at timestamptz not null default now()
);
create index if not exists tn_exercise_events_idx on private.tn_exercise_events(exercise_id,created_at desc);
alter table private.tn_drill_templates enable row level security;
alter table private.tn_continuity_exercises enable row level security;
alter table private.tn_exercise_step_results enable row level security;
alter table private.tn_exercise_events enable row level security;
revoke all on private.tn_drill_templates,private.tn_continuity_exercises,private.tn_exercise_step_results,private.tn_exercise_events from public,anon,authenticated;
revoke all on schema private from public,anon,authenticated;
grant usage on schema private to postgres;

insert into private.tn_drill_templates(template_key,title,scenario,objectives,exercise_type,criticality,steps) values
('public-site-outage','Public Website Outage','Public pages or Mission Control assets cannot be reached.','Validate detection, command, safe rollback and verification.','tabletop','high',
'[{"key":"detect","title":"Confirm and scope outage","guidance":"Verify from another device/network and identify affected pages."},{"key":"command","title":"Establish incident command","guidance":"Name incident, technical and communications leads."},{"key":"diagnose","title":"Review deployment evidence","guidance":"Inspect GitHub Actions, Pages status and recent commit."},{"key":"recover","title":"Select safe recovery path","guidance":"Agree rollback/redeploy; do not alter production in a tabletop."},{"key":"verify","title":"Validate recovery","guidance":"Check homepage, navigation, studio entry and mobile layout."},{"key":"communicate","title":"Close communications loop","guidance":"Prepare internal summary and any needed public update."}]'::jsonb),
('database-restore','Database Recovery & Data Integrity','Supabase Postgres is unavailable, degraded or may require restoration.','Practice recovery point selection, authorization and integrity validation.','tabletop','critical',
'[{"key":"impact","title":"Assess data and service impact","guidance":"Identify affected workflows and data window."},{"key":"backup","title":"Identify recovery point","guidance":"Review backup/PITR evidence; do not initiate a restore."},{"key":"authorize","title":"Confirm recovery authority","guidance":"Identify decision-maker and approvals."},{"key":"restore-plan","title":"Document restoration sequence","guidance":"Record proposed restore point, downtime and rollback constraints."},{"key":"integrity","title":"Define integrity checks","guidance":"List critical tables, RLS, authentication and workflow checks."},{"key":"reconcile","title":"Plan reconciliation","guidance":"Document communications and data reconciliation."}]'::jsonb),
('auth-lockout','Authentication & Access Disruption','Authorized team members cannot sign in or access Mission Control.','Restore access without weakening RLS or exposing privileged credentials.','tabletop','critical',
'[{"key":"scope","title":"Scope authentication impact","guidance":"Separate sign-in, token/session and database authorization issues."},{"key":"protect","title":"Preserve security controls","guidance":"Do not disable RLS or share privileged credentials."},{"key":"diagnose","title":"Review diagnostics","guidance":"Identify Auth logs, client configuration and recent changes."},{"key":"restore","title":"Plan controlled restoration","guidance":"Document supported recovery path."},{"key":"test","title":"Validate access boundaries","guidance":"Test authorized access and ensure unauthorized access remains denied."}]'::jsonb),
('scheduler-failure','Reminder Scheduler Failure','Reminder job stops, misses runs or creates duplicate notifications.','Practice diagnosis, idempotency review and delivery reconciliation.','functional','high',
'[{"key":"detect","title":"Capture failure","guidance":"Record job, run reference, timestamps and error."},{"key":"diagnose","title":"Inspect scheduler and processor","guidance":"Review cron history, function health and migration readiness."},{"key":"idempotency","title":"Assess replay safety","guidance":"Confirm dedupe behavior; do not replay during exercise."},{"key":"recover","title":"Document recovery action","guidance":"Record authorized plan and validation criteria."},{"key":"reconcile","title":"Reconcile reminder ledger","guidance":"Compare expected recipients, notifications and dedupe records."}]'::jsonb),
('broadcast-interruption','Live Broadcast Interruption','A planned broadcast is interrupted or cannot reach its destination.','Validate operator roles, standby messaging, fallback and archive checks.','functional','high',
'[{"key":"command","title":"Declare broadcast incident","guidance":"Identify broadcast lead and decision channel."},{"key":"diagnose","title":"Check local and destination health","guidance":"Review OBS/Streamlabs output, network and YouTube Studio."},{"key":"fallback","title":"Select approved fallback","guidance":"Use approved standby scene/message; do not start a public test stream."},{"key":"communicate","title":"Communicate schedule impact","guidance":"Prepare accurate internal and audience updates."},{"key":"archive","title":"Verify post-event archive","guidance":"Confirm replay, metadata and archive ownership."}]'::jsonb),
('contributor-continuity','Contributor & Production Continuity','A contributor, location or production resource becomes unavailable.','Validate handoffs, backup ownership, participant safety and release decisions.','tabletop','medium',
'[{"key":"impact","title":"Assess production impact","guidance":"Identify affected episode, tasks, sessions and deadlines."},{"key":"handoff","title":"Identify alternate owner","guidance":"Select authorized backup and document handoff."},{"key":"safeguards","title":"Check participant safeguards","guidance":"Preserve youth supervision, consent and private-link controls."},{"key":"reschedule","title":"Decide schedule changes","guidance":"Assess deadline impact without promising contributor compensation."},{"key":"communicate","title":"Document next steps","guidance":"Record approvals, communications and recovery milestones."}]'::jsonb)
on conflict(template_key) do nothing;

create or replace function public.tn_list_continuity_exercises()
returns jsonb language plpgsql security definer set search_path='' set row_security=off
as $fn$
declare v_templates jsonb;v_exercises jsonb;v_members jsonb;
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','broadcast_operator']) then raise exception 'Not authorized' using errcode='42501';end if;
 select coalesce(jsonb_agg(jsonb_build_object('template_key',template_key,'title',title,'scenario',scenario,'objectives',objectives,'exercise_type',exercise_type,'criticality',criticality,'steps',steps) order by criticality,title),'[]'::jsonb) into v_templates from private.tn_drill_templates where active;
 select coalesce(jsonb_agg(jsonb_build_object('id',e.id,'template_key',e.template_key,'template_title',t.title,'scenario',t.scenario,'objectives',t.objectives,'steps',t.steps,'exercise_type',e.exercise_type,'status',e.status,'planned_at',e.planned_at,'facilitator_member_id',e.facilitator_member_id,'facilitator_name',m.display_name,'scope',e.scope,'success_criteria',e.success_criteria,'after_action_summary',e.after_action_summary,'lessons_learned',e.lessons_learned,'corrective_actions',e.corrective_actions,'started_at',e.started_at,'completed_at',e.completed_at,'created_at',e.created_at,
 'results',(select coalesce(jsonb_agg(jsonb_build_object('id',r.id,'step_key',r.step_key,'result',r.result,'notes',r.notes,'created_at',r.created_at) order by r.created_at desc),'[]'::jsonb) from private.tn_exercise_step_results r where r.exercise_id=e.id),
 'events',(select coalesce(jsonb_agg(jsonb_build_object('event_type',v.event_type,'details',v.details,'created_at',v.created_at) order by v.created_at desc),'[]'::jsonb) from private.tn_exercise_events v where v.exercise_id=e.id)
 ) order by e.created_at desc),'[]'::jsonb) into v_exercises from private.tn_continuity_exercises e join private.tn_drill_templates t on t.template_key=e.template_key left join public.tn_team_members m on m.id=e.facilitator_member_id;
 select coalesce(jsonb_agg(jsonb_build_object('id',id,'display_name',display_name,'role',role) order by display_name),'[]'::jsonb) into v_members from public.tn_team_members where status='active' and role in('network_admin','executive_director','managing_producer','show_producer','broadcast_operator');
 return jsonb_build_object('templates',v_templates,'exercises',v_exercises,'facilitators',v_members,'generated_at',now());
end;$fn$;

create or replace function public.tn_create_continuity_exercise(p_template_key text,p_title text,p_exercise_type text,p_planned_at timestamptz,p_facilitator_member_id uuid,p_scope text,p_success_criteria text)
returns bigint language plpgsql security definer set search_path='' set row_security=off
as $fn$
declare v_id bigint;
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer']) then raise exception 'Not authorized' using errcode='42501';end if;
 if length(trim(coalesce(p_title,''))) not between 3 and 180 or p_exercise_type not in('tabletop','functional','technical') or length(coalesce(p_scope,''))>4000 or length(coalesce(p_success_criteria,''))>4000 then raise exception 'Invalid exercise details' using errcode='22023';end if;
 if not exists(select 1 from private.tn_drill_templates where template_key=p_template_key and active) then raise exception 'Unknown template' using errcode='22023';end if;
 if p_facilitator_member_id is not null and not exists(select 1 from public.tn_team_members where id=p_facilitator_member_id and status='active') then raise exception 'Facilitator must be active' using errcode='22023';end if;
 insert into private.tn_continuity_exercises(template_key,title,exercise_type,planned_at,facilitator_member_id,scope,success_criteria,created_by)
 values(p_template_key,trim(p_title),p_exercise_type,p_planned_at,p_facilitator_member_id,coalesce(p_scope,''),coalesce(p_success_criteria,''),auth.uid()) returning id into v_id;
 insert into private.tn_exercise_events(exercise_id,event_type,details,actor_user_id) values(v_id,'exercise_created',jsonb_build_object('status','planned','template_key',p_template_key),auth.uid());
 return v_id;
end;$fn$;

create or replace function public.tn_update_continuity_exercise(p_exercise_id bigint,p_status text,p_facilitator_member_id uuid,p_note text default '')
returns boolean language plpgsql security definer set search_path='' set row_security=off
as $fn$
declare v_old text;
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer']) then raise exception 'Not authorized' using errcode='42501';end if;
 if p_status not in('planned','scheduled','in_progress','cancelled') or length(coalesce(p_note,''))>4000 then raise exception 'Invalid status or note' using errcode='22023';end if;
 if p_facilitator_member_id is not null and not exists(select 1 from public.tn_team_members where id=p_facilitator_member_id and status='active') then raise exception 'Facilitator must be active' using errcode='22023';end if;
 select status into v_old from private.tn_continuity_exercises where id=p_exercise_id for update;
 if not found then raise exception 'Exercise not found' using errcode='P0002';end if;
 update private.tn_continuity_exercises set status=p_status,facilitator_member_id=p_facilitator_member_id,started_at=case when p_status='in_progress' then coalesce(started_at,now()) else started_at end,updated_at=now() where id=p_exercise_id;
 insert into private.tn_exercise_events(exercise_id,event_type,details,actor_user_id) values(p_exercise_id,'status_changed',jsonb_build_object('from',v_old,'to',p_status,'note',coalesce(p_note,'')),auth.uid());
 return true;
end;$fn$;

create or replace function public.tn_record_exercise_step(p_exercise_id bigint,p_step_key text,p_result text,p_notes text default '')
returns bigint language plpgsql security definer set search_path='' set row_security=off
as $fn$
declare v_template text;v_id bigint;
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer']) then raise exception 'Not authorized' using errcode='42501';end if;
 if p_result not in('pass','fail','blocked','not_tested') or length(coalesce(p_notes,''))>4000 then raise exception 'Invalid step result' using errcode='22023';end if;
 select template_key into v_template from private.tn_continuity_exercises where id=p_exercise_id and status='in_progress' for update;
 if not found then raise exception 'Exercise must be in progress' using errcode='22023';end if;
 if not exists(select 1 from private.tn_drill_templates t,jsonb_array_elements(t.steps) as step(value) where t.template_key=v_template and step.value->>'key'=p_step_key) then raise exception 'Step does not belong to template' using errcode='22023';end if;
 insert into private.tn_exercise_step_results(exercise_id,step_key,result,notes,recorded_by) values(p_exercise_id,p_step_key,p_result,coalesce(p_notes,''),auth.uid()) returning id into v_id;
 insert into private.tn_exercise_events(exercise_id,event_type,details,actor_user_id) values(p_exercise_id,'step_result_recorded',jsonb_build_object('step_key',p_step_key,'result',p_result,'result_id',v_id),auth.uid());
 return v_id;
end;$fn$;

create or replace function public.tn_complete_continuity_exercise(p_exercise_id bigint,p_summary text,p_lessons text,p_actions text)
returns boolean language plpgsql security definer set search_path='' set row_security=off
as $fn$
declare v_status text;
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer']) then raise exception 'Not authorized' using errcode='42501';end if;
 if length(trim(coalesce(p_summary,'')))<10 or length(p_summary)>6000 or length(coalesce(p_lessons,''))>6000 or length(coalesce(p_actions,''))>6000 then raise exception 'After-action report invalid' using errcode='22023';end if;
 select status into v_status from private.tn_continuity_exercises where id=p_exercise_id for update;
 if not found or v_status<>'in_progress' then raise exception 'Only an in-progress exercise can be completed' using errcode='22023';end if;
 if not exists(select 1 from private.tn_exercise_step_results where exercise_id=p_exercise_id) then raise exception 'Record at least one step result before completion' using errcode='22023';end if;
 update private.tn_continuity_exercises set status='completed',completed_at=now(),after_action_summary=p_summary,lessons_learned=coalesce(p_lessons,''),corrective_actions=coalesce(p_actions,''),updated_at=now() where id=p_exercise_id;
 insert into private.tn_exercise_events(exercise_id,event_type,details,actor_user_id) values(p_exercise_id,'exercise_completed',jsonb_build_object('summary',p_summary,'lessons',p_lessons,'corrective_actions',p_actions),auth.uid());
 return true;
end;$fn$;

revoke all on function public.tn_list_continuity_exercises() from public,anon;
revoke all on function public.tn_create_continuity_exercise(text,text,text,timestamptz,uuid,text,text) from public,anon;
revoke all on function public.tn_update_continuity_exercise(bigint,text,uuid,text) from public,anon;
revoke all on function public.tn_record_exercise_step(bigint,text,text,text) from public,anon;
revoke all on function public.tn_complete_continuity_exercise(bigint,text,text,text) from public,anon;
grant execute on function public.tn_list_continuity_exercises() to authenticated;
grant execute on function public.tn_create_continuity_exercise(text,text,text,timestamptz,uuid,text,text) to authenticated;
grant execute on function public.tn_update_continuity_exercise(bigint,text,uuid,text) to authenticated;
grant execute on function public.tn_record_exercise_step(bigint,text,text,text) to authenticated;
grant execute on function public.tn_complete_continuity_exercise(bigint,text,text,text) to authenticated;
