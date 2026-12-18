-- Community 16.0: event task board and private incident reporting
create table if not exists public.community_event_ops_tasks(
 id uuid primary key default gen_random_uuid(),
 event_id uuid not null references public.community_events(id) on delete cascade,
 title text not null check(length(btrim(title)) between 3 and 120),
 description text check(description is null or length(description)<=1000),
 assigned_user_id uuid references auth.users(id) on delete set null,
 created_by uuid not null references auth.users(id),
 completed_by uuid references auth.users(id),
 completed_at timestamptz,
 sort_order integer not null default 0,
 created_at timestamptz not null default now(),
 check((completed_at is null and completed_by is null) or (completed_at is not null and completed_by is not null))
);
create index if not exists community_event_ops_tasks_event_idx on public.community_event_ops_tasks(event_id,sort_order,created_at);
alter table public.community_event_ops_tasks enable row level security;
revoke all on public.community_event_ops_tasks from anon,authenticated;
grant select,insert,delete on public.community_event_ops_tasks to authenticated;
create policy "Hosts and assigned staff view event tasks" on public.community_event_ops_tasks for select to authenticated using(
 exists(select 1 from public.community_events e where e.id=public.community_event_ops_tasks.event_id and e.host_id=(select auth.uid()))
 or exists(select 1 from public.community_event_checkin_staff s where s.event_id=public.community_event_ops_tasks.event_id and s.user_id=(select auth.uid()))
);
create policy "Hosts create event tasks" on public.community_event_ops_tasks for insert to authenticated with check(
 created_by=(select auth.uid()) and exists(select 1 from public.community_events e where e.id=public.community_event_ops_tasks.event_id and e.host_id=(select auth.uid()))
 and (assigned_user_id is null or exists(select 1 from public.community_event_checkin_staff s where s.event_id=public.community_event_ops_tasks.event_id and s.user_id=assigned_user_id))
);
create policy "Hosts delete event tasks" on public.community_event_ops_tasks for delete to authenticated using(
 exists(select 1 from public.community_events e where e.id=public.community_event_ops_tasks.event_id and e.host_id=(select auth.uid()))
);
create or replace function public.complete_community_event_ops_task(p_task_id uuid,p_completed boolean)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare v_task public.community_event_ops_tasks%rowtype; v_actor uuid:=auth.uid();
begin
 if v_actor is null then raise exception 'authentication_required' using errcode='28000'; end if;
 select * into v_task from public.community_event_ops_tasks t where t.id=p_task_id for update;
 if not found then return jsonb_build_object('status','not_found'); end if;
 if not exists(select 1 from public.community_events e where e.id=v_task.event_id and e.host_id=v_actor)
  and not (v_task.assigned_user_id=v_actor and exists(select 1 from public.community_event_checkin_staff s where s.event_id=v_task.event_id and s.user_id=v_actor)) then
  raise exception 'event_host_or_assigned_task_staff_required' using errcode='42501';
 end if;
 update public.community_event_ops_tasks set completed_at=case when p_completed then now() else null end,completed_by=case when p_completed then v_actor else null end where id=p_task_id;
 return jsonb_build_object('status','updated','completed',p_completed);
end;$function$;
revoke all on function public.complete_community_event_ops_task(uuid,boolean) from public,anon;
grant execute on function public.complete_community_event_ops_task(uuid,boolean) to authenticated;

create table if not exists public.community_event_incidents(
 id uuid primary key default gen_random_uuid(),
 event_id uuid not null references public.community_events(id) on delete cascade,
 reported_by uuid not null references auth.users(id),
 category text not null check(category in ('safety','facility','schedule','accessibility','conduct','other')),
 severity text not null check(severity in ('low','medium','high','urgent')),
 summary text not null check(length(btrim(summary)) between 5 and 140),
 details text check(details is null or length(details)<=3000),
 status text not null default 'open' check(status in ('open','resolved')),
 created_at timestamptz not null default now(),
 resolved_by uuid references auth.users(id),
 resolved_at timestamptz,
 check((status='open' and resolved_at is null and resolved_by is null) or (status='resolved' and resolved_at is not null and resolved_by is not null))
);
create index if not exists community_event_incidents_event_idx on public.community_event_incidents(event_id,created_at desc);
alter table public.community_event_incidents enable row level security;
revoke all on public.community_event_incidents from anon,authenticated;
grant select,insert,update on public.community_event_incidents to authenticated;
create policy "Hosts read event incidents" on public.community_event_incidents for select to authenticated using(
 exists(select 1 from public.community_events e where e.id=public.community_event_ops_tasks.event_id and e.host_id=(select auth.uid()))
);
create policy "Hosts and assigned staff report incidents" on public.community_event_incidents for insert to authenticated with check(
 reported_by=(select auth.uid()) and (
  exists(select 1 from public.community_events e where e.id=public.community_event_ops_tasks.event_id and e.host_id=(select auth.uid()))
  or exists(select 1 from public.community_event_checkin_staff s where s.event_id=public.community_event_ops_tasks.event_id and s.user_id=(select auth.uid()))
 )
);
create policy "Hosts resolve event incidents" on public.community_event_incidents for update to authenticated using(
 exists(select 1 from public.community_events e where e.id=public.community_event_ops_tasks.event_id and e.host_id=(select auth.uid()))
) with check(
 exists(select 1 from public.community_events e where e.id=public.community_event_ops_tasks.event_id and e.host_id=(select auth.uid()))
);
