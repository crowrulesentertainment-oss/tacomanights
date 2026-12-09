-- Tacoma Nights Mission Control: Corrective / Preventive Action and Risk Ownership
-- Apply after migrations 001–012. No automatic remediation is performed.
create schema if not exists private;

create table if not exists private.tn_risk_register (
 id bigint generated always as identity primary key,
 title text not null check(length(trim(title)) between 3 and 180),
 description text not null default '',
 category text not null check(category in('operational','editorial','technical','security','privacy','safeguarding','continuity','reputation','financial','compliance','other')),
 likelihood smallint not null check(likelihood between 1 and 5),
 impact smallint not null check(impact between 1 and 5),
 residual_likelihood smallint check(residual_likelihood between 1 and 5),
 residual_impact smallint check(residual_impact between 1 and 5),
 status text not null default 'identified' check(status in('identified','assessing','mitigating','accepted','monitoring','closed')),
 owner_member_id uuid references public.tn_team_members(id) on delete set null,
 review_due date,
 acceptance_rationale text,
 acceptance_expires_on date,
 created_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 check(length(description)<=6000),
 check(status<>'accepted' or (length(trim(coalesce(acceptance_rationale,'')))>=10 and acceptance_expires_on is not null)),
 check((residual_likelihood is null)=(residual_impact is null))
);
create index if not exists tn_risk_register_status_idx on private.tn_risk_register(status,review_due);
create index if not exists tn_risk_register_owner_idx on private.tn_risk_register(owner_member_id);

create table if not exists private.tn_capa_cases (
 id bigint generated always as identity primary key,
 title text not null check(length(trim(title)) between 3 and 180),
 description text not null default '',
 source_type text not null check(source_type in('incident','audit','exercise','production','risk','feedback','review','other')),
 source_reference text,
 severity text not null check(severity in('low','medium','high','critical')),
 status text not null default 'open' check(status in('open','investigating','containment','action_in_progress','verification','resolved','closed','reopened')),
 risk_id bigint references private.tn_risk_register(id) on delete set null,
 owner_member_id uuid references public.tn_team_members(id) on delete set null,
 root_cause text,
 containment text,
 verification_method text,
 effectiveness_review text,
 due_date date,
 opened_at timestamptz not null default now(),
 resolved_at timestamptz,
 created_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 check(length(description)<=6000),
 check(length(coalesce(source_reference,''))<=500),
 check(length(coalesce(root_cause,''))<=6000),
 check(length(coalesce(containment,''))<=4000),
 check(length(coalesce(verification_method,''))<=4000),
 check(length(coalesce(effectiveness_review,''))<=4000)
);
create index if not exists tn_capa_cases_status_idx on private.tn_capa_cases(status,severity,due_date);
create index if not exists tn_capa_cases_owner_idx on private.tn_capa_cases(owner_member_id);

create table if not exists private.tn_capa_actions (
 id bigint generated always as identity primary key,
 capa_id bigint not null references private.tn_capa_cases(id) on delete cascade,
 title text not null check(length(trim(title)) between 3 and 180),
 description text not null default '',
 action_type text not null default 'corrective' check(action_type in('corrective','preventive','containment','verification')),
 owner_member_id uuid references public.tn_team_members(id) on delete set null,
 due_date date,
 status text not null default 'open' check(status in('open','in_progress','blocked','completed','verified','cancelled')),
 completion_evidence text,
 verification_notes text,
 completed_at timestamptz,
 verified_at timestamptz,
 verified_by uuid references auth.users(id) on delete set null,
 created_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 check(length(description)<=4000),
 check(length(coalesce(completion_evidence,''))<=4000),
 check(length(coalesce(verification_notes,''))<=4000)
);
create index if not exists tn_capa_actions_case_idx on private.tn_capa_actions(capa_id,status,due_date);

create table if not exists private.tn_capa_events (
 id bigint generated always as identity primary key,
 entity_type text not null check(entity_type in('risk','capa','action')),
 entity_id bigint not null,
 event_type text not null,
 details jsonb not null default '{}'::jsonb,
 actor_user_id uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now()
);
create index if not exists tn_capa_events_entity_idx on private.tn_capa_events(entity_type,entity_id,created_at desc);

alter table private.tn_risk_register enable row level security;
alter table private.tn_capa_cases enable row level security;
alter table private.tn_capa_actions enable row level security;
alter table private.tn_capa_events enable row level security;
revoke all on private.tn_risk_register,private.tn_capa_cases,private.tn_capa_actions,private.tn_capa_events from public,anon,authenticated;

create or replace function public.tn_list_capa_workspace()
returns jsonb language plpgsql security definer set search_path='' set row_security=off
as $fn$
declare v_risks jsonb;v_cases jsonb;v_members jsonb;
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','editorial_reviewer','community_manager','broadcast_operator']) then raise exception 'Not authorized' using errcode='42501';end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',r.id,'title',r.title,'description',r.description,'category',r.category,'likelihood',r.likelihood,'impact',r.impact,'score',r.likelihood*r.impact,'residual_likelihood',r.residual_likelihood,'residual_impact',r.residual_impact,'residual_score',r.residual_likelihood*r.residual_impact,'status',r.status,'owner_member_id',r.owner_member_id,'owner_name',m.display_name,'review_due',r.review_due,'acceptance_rationale',r.acceptance_rationale,'acceptance_expires_on',r.acceptance_expires_on,'created_at',r.created_at,'updated_at',r.updated_at) order by (r.likelihood*r.impact) desc,r.updated_at desc),'[]'::jsonb)
 into v_risks from private.tn_risk_register r left join public.tn_team_members m on m.id=r.owner_member_id;
 select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'title',c.title,'description',c.description,'source_type',c.source_type,'source_reference',c.source_reference,'severity',c.severity,'status',c.status,'risk_id',c.risk_id,'risk_title',r.title,'owner_member_id',c.owner_member_id,'owner_name',m.display_name,'root_cause',c.root_cause,'containment',c.containment,'verification_method',c.verification_method,'effectiveness_review',c.effectiveness_review,'due_date',c.due_date,'opened_at',c.opened_at,'resolved_at',c.resolved_at,'created_at',c.created_at,'updated_at',c.updated_at,
 'actions',(select coalesce(jsonb_agg(jsonb_build_object('id',a.id,'title',a.title,'description',a.description,'action_type',a.action_type,'owner_member_id',a.owner_member_id,'owner_name',am.display_name,'due_date',a.due_date,'status',a.status,'completion_evidence',a.completion_evidence,'verification_notes',a.verification_notes,'completed_at',a.completed_at,'verified_at',a.verified_at) order by a.created_at),'[]'::jsonb) from private.tn_capa_actions a left join public.tn_team_members am on am.id=a.owner_member_id where a.capa_id=c.id),
 'events',(select coalesce(jsonb_agg(jsonb_build_object('event_type',e.event_type,'details',e.details,'created_at',e.created_at) order by e.created_at desc),'[]'::jsonb) from private.tn_capa_events e where (e.entity_type='capa' and e.entity_id=c.id) or (e.entity_type='action' and e.entity_id in(select id from private.tn_capa_actions where capa_id=c.id))
 )) order by case c.severity when 'critical' then 1 when 'high' then 2 when 'medium' then 3 else 4 end,c.updated_at desc),'[]'::jsonb)
 into v_cases from private.tn_capa_cases c left join private.tn_risk_register r on r.id=c.risk_id left join public.tn_team_members m on m.id=c.owner_member_id;
 select coalesce(jsonb_agg(jsonb_build_object('id',id,'display_name',display_name,'role',role) order by display_name),'[]'::jsonb) into v_members from public.tn_team_members where status='active';
 return jsonb_build_object('risks',v_risks,'cases',v_cases,'members',v_members,'generated_at',now());
end;$fn$;

create or replace function public.tn_create_risk(p_title text,p_description text,p_category text,p_likelihood integer,p_impact integer,p_owner_member_id uuid,p_review_due date)
returns bigint language plpgsql security definer set search_path='' set row_security=off
as $fn$
declare v_id bigint;
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer']) then raise exception 'Not authorized' using errcode='42501';end if;
 if length(trim(coalesce(p_title,''))) not between 3 and 180 or length(coalesce(p_description,''))>6000 or p_category not in('operational','editorial','technical','security','privacy','safeguarding','continuity','reputation','financial','compliance','other') or p_likelihood not between 1 and 5 or p_impact not between 1 and 5 then raise exception 'Invalid risk details' using errcode='22023';end if;
 if p_owner_member_id is not null and not exists(select 1 from public.tn_team_members where id=p_owner_member_id and status='active') then raise exception 'Risk owner must be active' using errcode='22023';end if;
 insert into private.tn_risk_register(title,description,category,likelihood,impact,owner_member_id,review_due,created_by) values(trim(p_title),coalesce(p_description,''),p_category,p_likelihood,p_impact,p_owner_member_id,p_review_due,auth.uid()) returning id into v_id;
 insert into private.tn_capa_events(entity_type,entity_id,event_type,details,actor_user_id) values('risk',v_id,'risk_created',jsonb_build_object('title',trim(p_title),'score',p_likelihood*p_impact),auth.uid());
 return v_id;
end;$fn$;

create or replace function public.tn_update_risk(p_risk_id bigint,p_status text,p_owner_member_id uuid,p_residual_likelihood integer,p_residual_impact integer,p_acceptance_rationale text,p_acceptance_expires_on date,p_review_due date)
returns boolean language plpgsql security definer set search_path='' set row_security=off
as $fn$
declare v_old text;
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer']) then raise exception 'Not authorized' using errcode='42501';end if;
 if p_status not in('identified','assessing','mitigating','accepted','monitoring','closed') or length(coalesce(p_acceptance_rationale,''))>4000 or (p_residual_likelihood is not null and p_residual_likelihood not between 1 and 5) or (p_residual_impact is not null and p_residual_impact not between 1 and 5) or ((p_residual_likelihood is null)<>(p_residual_impact is null)) then raise exception 'Invalid risk update' using errcode='22023';end if;
 if p_status='accepted' and (length(trim(coalesce(p_acceptance_rationale,'')))<10 or p_acceptance_expires_on is null or p_acceptance_expires_on<current_date) then raise exception 'Risk acceptance requires a rationale and a future expiry date' using errcode='22023';end if;
 if p_owner_member_id is not null and not exists(select 1 from public.tn_team_members where id=p_owner_member_id and status='active') then raise exception 'Risk owner must be active' using errcode='22023';end if;
 select status into v_old from private.tn_risk_register where id=p_risk_id for update;
 if not found then raise exception 'Risk not found' using errcode='P0002';end if;
 update private.tn_risk_register set status=p_status,owner_member_id=p_owner_member_id,residual_likelihood=p_residual_likelihood,residual_impact=p_residual_impact,acceptance_rationale=case when p_status='accepted' then p_acceptance_rationale else null end,acceptance_expires_on=case when p_status='accepted' then p_acceptance_expires_on else null end,review_due=p_review_due,updated_at=now() where id=p_risk_id;
 insert into private.tn_capa_events(entity_type,entity_id,event_type,details,actor_user_id) values('risk',p_risk_id,'risk_updated',jsonb_build_object('from',v_old,'to',p_status,'residual_likelihood',p_residual_likelihood,'residual_impact',p_residual_impact),auth.uid());
 return true;
end;$fn$;

create or replace function public.tn_create_capa_case(p_title text,p_description text,p_source_type text,p_source_reference text,p_severity text,p_risk_id bigint,p_owner_member_id uuid,p_due_date date)
returns bigint language plpgsql security definer set search_path='' set row_security=off
as $fn$
declare v_id bigint;
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer']) then raise exception 'Not authorized' using errcode='42501';end if;
 if length(trim(coalesce(p_title,''))) not between 3 and 180 or length(coalesce(p_description,''))>6000 or length(coalesce(p_source_reference,''))>500 or p_source_type not in('incident','audit','exercise','production','risk','feedback','review','other') or p_severity not in('low','medium','high','critical') then raise exception 'Invalid CAPA details' using errcode='22023';end if;
 if p_risk_id is not null and not exists(select 1 from private.tn_risk_register where id=p_risk_id) then raise exception 'Linked risk not found' using errcode='22023';end if;
 if p_owner_member_id is not null and not exists(select 1 from public.tn_team_members where id=p_owner_member_id and status='active') then raise exception 'CAPA owner must be active' using errcode='22023';end if;
 insert into private.tn_capa_cases(title,description,source_type,source_reference,severity,risk_id,owner_member_id,due_date,created_by) values(trim(p_title),coalesce(p_description,''),p_source_type,nullif(p_source_reference,''),p_severity,p_risk_id,p_owner_member_id,p_due_date,auth.uid()) returning id into v_id;
 insert into private.tn_capa_events(entity_type,entity_id,event_type,details,actor_user_id) values('capa',v_id,'capa_created',jsonb_build_object('title',trim(p_title),'severity',p_severity,'source_type',p_source_type),auth.uid());
 return v_id;
end;$fn$;

create or replace function public.tn_update_capa_case(p_capa_id bigint,p_status text,p_owner_member_id uuid,p_root_cause text,p_containment text,p_verification_method text,p_effectiveness_review text,p_due_date date)
returns boolean language plpgsql security definer set search_path='' set row_security=off
as $fn$
declare v_old text;
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer']) then raise exception 'Not authorized' using errcode='42501';end if;
 if p_status not in('open','investigating','containment','action_in_progress','verification','reopened') or length(coalesce(p_root_cause,''))>6000 or length(coalesce(p_containment,''))>4000 or length(coalesce(p_verification_method,''))>4000 or length(coalesce(p_effectiveness_review,''))>4000 then raise exception 'Invalid CAPA update' using errcode='22023';end if;
 if p_owner_member_id is not null and not exists(select 1 from public.tn_team_members where id=p_owner_member_id and status='active') then raise exception 'CAPA owner must be active' using errcode='22023';end if;
 select status into v_old from private.tn_capa_cases where id=p_capa_id for update;
 if not found then raise exception 'CAPA case not found' using errcode='P0002';end if;
 update private.tn_capa_cases set status=p_status,owner_member_id=p_owner_member_id,root_cause=coalesce(p_root_cause,''),containment=coalesce(p_containment,''),verification_method=coalesce(p_verification_method,''),effectiveness_review=coalesce(p_effectiveness_review,''),due_date=p_due_date,resolved_at=null,updated_at=now() where id=p_capa_id;
 insert into private.tn_capa_events(entity_type,entity_id,event_type,details,actor_user_id) values('capa',p_capa_id,'capa_updated',jsonb_build_object('from',v_old,'to',p_status),auth.uid());
 return true;
end;$fn$;

create or replace function public.tn_add_capa_action(p_capa_id bigint,p_title text,p_description text,p_action_type text,p_owner_member_id uuid,p_due_date date)
returns bigint language plpgsql security definer set search_path='' set row_security=off
as $fn$
declare v_id bigint;
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer']) then raise exception 'Not authorized' using errcode='42501';end if;
 if length(trim(coalesce(p_title,''))) not between 3 and 180 or length(coalesce(p_description,''))>4000 or p_action_type not in('corrective','preventive','containment','verification') then raise exception 'Invalid action details' using errcode='22023';end if;
 if not exists(select 1 from private.tn_capa_cases where id=p_capa_id and status not in('closed','resolved')) then raise exception 'CAPA must be active' using errcode='22023';end if;
 if p_owner_member_id is not null and not exists(select 1 from public.tn_team_members where id=p_owner_member_id and status='active') then raise exception 'Action owner must be active' using errcode='22023';end if;
 insert into private.tn_capa_actions(capa_id,title,description,action_type,owner_member_id,due_date,created_by) values(p_capa_id,trim(p_title),coalesce(p_description,''),p_action_type,p_owner_member_id,p_due_date,auth.uid()) returning id into v_id;
 insert into private.tn_capa_events(entity_type,entity_id,event_type,details,actor_user_id) values('action',v_id,'action_created',jsonb_build_object('capa_id',p_capa_id,'title',trim(p_title),'action_type',p_action_type),auth.uid());
 return v_id;
end;$fn$;

create or replace function public.tn_update_capa_action(p_action_id bigint,p_status text,p_completion_evidence text,p_verification_notes text)
returns boolean language plpgsql security definer set search_path='' set row_security=off
as $fn$
declare v_old text;v_capa bigint;
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer']) then raise exception 'Not authorized' using errcode='42501';end if;
 if p_status not in('open','in_progress','blocked','completed','cancelled') or length(coalesce(p_completion_evidence,''))>4000 or length(coalesce(p_verification_notes,''))>4000 then raise exception 'Invalid action update' using errcode='22023';end if;
 select status,capa_id into v_old,v_capa from private.tn_capa_actions where id=p_action_id for update;
 if not found then raise exception 'Action not found' using errcode='P0002';end if;
 update private.tn_capa_actions set status=p_status,completion_evidence=coalesce(p_completion_evidence,''),verification_notes=coalesce(p_verification_notes,''),completed_at=case when p_status='completed' then coalesce(completed_at,now()) else completed_at end,updated_at=now() where id=p_action_id;
 insert into private.tn_capa_events(entity_type,entity_id,event_type,details,actor_user_id) values('action',p_action_id,'action_status_changed',jsonb_build_object('capa_id',v_capa,'from',v_old,'to',p_status),auth.uid());
 return true;
end;$fn$;

create or replace function public.tn_verify_capa_action(p_action_id bigint,p_verification_notes text)
returns boolean language plpgsql security definer set search_path='' set row_security=off
as $fn$
declare v_capa bigint;
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer']) then raise exception 'Not authorized' using errcode='42501';end if;
 if length(trim(coalesce(p_verification_notes,'')))<10 or length(p_verification_notes)>4000 then raise exception 'Verification notes are required' using errcode='22023';end if;
 update private.tn_capa_actions set status='verified',verification_notes=p_verification_notes,verified_at=now(),verified_by=auth.uid(),updated_at=now() where id=p_action_id and status='completed' returning capa_id into v_capa;
 if not found then raise exception 'Only completed actions can be verified' using errcode='22023';end if;
 insert into private.tn_capa_events(entity_type,entity_id,event_type,details,actor_user_id) values('action',p_action_id,'action_verified',jsonb_build_object('capa_id',v_capa,'verification_notes',p_verification_notes),auth.uid());
 return true;
end;$fn$;

create or replace function public.tn_close_capa_case(p_capa_id bigint,p_verification_method text,p_effectiveness_review text)
returns boolean language plpgsql security definer set search_path='' set row_security=off
as $fn$
declare v_count integer;v_verified integer;v_old text;
begin
 if auth.uid() is null or not public.tn_has_role(array['network_admin','executive_director','managing_producer']) then raise exception 'Not authorized' using errcode='42501';end if;
 if length(trim(coalesce(p_verification_method,'')))<10 or length(trim(coalesce(p_effectiveness_review,'')))<10 or length(p_verification_method)>4000 or length(p_effectiveness_review)>4000 then raise exception 'Closure requires documented verification and effectiveness review' using errcode='22023';end if;
 select status into v_old from private.tn_capa_cases where id=p_capa_id for update;
 if not found then raise exception 'CAPA case not found' using errcode='P0002';end if;
 select count(*) filter(where status not in('verified','cancelled')),count(*) filter(where status='verified') into v_count,v_verified from private.tn_capa_actions where capa_id=p_capa_id;
 if v_verified=0 then raise exception 'At least one corrective or preventive action must be independently verified before closure' using errcode='22023';end if;
 if v_count>0 then raise exception 'All non-cancelled actions must be verified before closure' using errcode='22023';end if;
 update private.tn_capa_cases set status='closed',verification_method=p_verification_method,effectiveness_review=p_effectiveness_review,resolved_at=now(),updated_at=now() where id=p_capa_id;
 insert into private.tn_capa_events(entity_type,entity_id,event_type,details,actor_user_id) values('capa',p_capa_id,'capa_closed',jsonb_build_object('from',v_old,'verification_method',p_verification_method,'effectiveness_review',p_effectiveness_review),auth.uid());
 return true;
end;$fn$;

revoke all on function public.tn_list_capa_workspace() from public,anon;
revoke all on function public.tn_create_risk(text,text,text,integer,integer,uuid,date) from public,anon;
revoke all on function public.tn_update_risk(bigint,text,uuid,integer,integer,text,date,date) from public,anon;
revoke all on function public.tn_create_capa_case(text,text,text,text,text,bigint,uuid,date) from public,anon;
revoke all on function public.tn_update_capa_case(bigint,text,uuid,text,text,text,text,date) from public,anon;
revoke all on function public.tn_add_capa_action(bigint,text,text,text,uuid,date) from public,anon;
revoke all on function public.tn_update_capa_action(bigint,text,text,text) from public,anon;
revoke all on function public.tn_verify_capa_action(bigint,text) from public,anon;
revoke all on function public.tn_close_capa_case(bigint,text,text) from public,anon;
grant execute on function public.tn_list_capa_workspace() to authenticated;
grant execute on function public.tn_create_risk(text,text,text,integer,integer,uuid,date) to authenticated;
grant execute on function public.tn_update_risk(bigint,text,uuid,integer,integer,text,date,date) to authenticated;
grant execute on function public.tn_create_capa_case(text,text,text,text,text,bigint,uuid,date) to authenticated;
grant execute on function public.tn_update_capa_case(bigint,text,uuid,text,text,text,text,date) to authenticated;
grant execute on function public.tn_add_capa_action(bigint,text,text,text,uuid,date) to authenticated;
grant execute on function public.tn_update_capa_action(bigint,text,text,text) to authenticated;
grant execute on function public.tn_verify_capa_action(bigint,text) to authenticated;
grant execute on function public.tn_close_capa_case(bigint,text,text) to authenticated;
