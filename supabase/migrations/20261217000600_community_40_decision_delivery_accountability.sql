-- Community 40.0: decision delivery, milestone tracking and public accountability
create table public.tn_gov_delivery_projects_40 (
 id uuid primary key default gen_random_uuid(),
 proposal_id uuid not null unique references public.tn_gov_proposals_39(id) on delete restrict,
 title text not null, public_summary text not null, accountable_team text,
 approved_budget numeric(12,2) not null default 0 check(approved_budget>=0),
 project_status text not null default 'planned' check(project_status in ('planned','in_progress','at_risk','paused','completed','cancelled')),
 start_date date, target_date date, completed_at timestamptz,
 created_by uuid references auth.users(id), created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table public.tn_gov_delivery_milestones_40 (
 id uuid primary key default gen_random_uuid(),
 project_id uuid not null references public.tn_gov_delivery_projects_40(id) on delete cascade,
 title text not null, description text, due_date date,
 milestone_status text not null default 'planned' check(milestone_status in ('planned','in_progress','blocked','completed')),
 completed_at timestamptz, sort_order integer not null default 0,
 created_at timestamptz not null default now()
);
create table public.tn_gov_delivery_expenses_40 (
 id uuid primary key default gen_random_uuid(),
 project_id uuid not null references public.tn_gov_delivery_projects_40(id) on delete cascade,
 amount numeric(12,2) not null check(amount>0), expense_date date not null default current_date,
 category text not null, public_description text not null, receipt_reference text,
 recorded_by uuid references auth.users(id), created_at timestamptz not null default now()
);
create table public.tn_gov_delivery_updates_40 (
 id uuid primary key default gen_random_uuid(),
 project_id uuid not null references public.tn_gov_delivery_projects_40(id) on delete cascade,
 headline text not null, update_body text not null,
 progress_percent integer check(progress_percent between 0 and 100),
 update_status text not null default 'published' check(update_status in ('draft','published','archived')),
 published_at timestamptz, created_by uuid references auth.users(id), created_at timestamptz not null default now()
);
create table public.tn_gov_delivery_feedback_40 (
 id uuid primary key default gen_random_uuid(),
 project_id uuid not null references public.tn_gov_delivery_projects_40(id) on delete cascade,
 member_user_id uuid not null references auth.users(id),
 feedback_type text not null check(feedback_type in ('question','concern','suggestion','recognition')),
 subject text not null, details text not null,
 feedback_status text not null default 'received' check(feedback_status in ('received','reviewing','responded','closed')),
 admin_response text, reviewed_by uuid references auth.users(id), reviewed_at timestamptz,
 created_at timestamptz not null default now()
);
create index on public.tn_gov_delivery_milestones_40(project_id,sort_order);
create index on public.tn_gov_delivery_expenses_40(project_id,expense_date);
create index on public.tn_gov_delivery_updates_40(project_id,published_at desc);
create index on public.tn_gov_delivery_feedback_40(project_id,member_user_id);
alter table public.tn_gov_delivery_projects_40 enable row level security;
alter table public.tn_gov_delivery_milestones_40 enable row level security;
alter table public.tn_gov_delivery_expenses_40 enable row level security;
alter table public.tn_gov_delivery_updates_40 enable row level security;
alter table public.tn_gov_delivery_feedback_40 enable row level security;
create policy "40 public projects" on public.tn_gov_delivery_projects_40 for select to anon,authenticated using (project_status in ('planned','in_progress','at_risk','paused','completed') or (select public.crowrules_is_admin()));
create policy "40 admins manage projects" on public.tn_gov_delivery_projects_40 for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()));
create policy "40 public milestones" on public.tn_gov_delivery_milestones_40 for select to anon,authenticated using (exists(select 1 from public.tn_gov_delivery_projects_40 p where p.id=project_id and p.project_status in ('planned','in_progress','at_risk','paused','completed')));
create policy "40 admins manage milestones" on public.tn_gov_delivery_milestones_40 for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()));
create policy "40 public expenses" on public.tn_gov_delivery_expenses_40 for select to anon,authenticated using (exists(select 1 from public.tn_gov_delivery_projects_40 p where p.id=project_id and p.project_status in ('planned','in_progress','at_risk','paused','completed')));
create policy "40 admins manage expenses" on public.tn_gov_delivery_expenses_40 for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()));
create policy "40 public updates" on public.tn_gov_delivery_updates_40 for select to anon,authenticated using (update_status='published' and exists(select 1 from public.tn_gov_delivery_projects_40 p where p.id=project_id and p.project_status in ('planned','in_progress','at_risk','paused','completed')));
create policy "40 admins manage updates" on public.tn_gov_delivery_updates_40 for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()));
create policy "40 own feedback or admin" on public.tn_gov_delivery_feedback_40 for select to authenticated using (member_user_id=(select auth.uid()) or (select public.crowrules_is_admin()));
create policy "40 members submit feedback" on public.tn_gov_delivery_feedback_40 for insert to authenticated with check (member_user_id=(select auth.uid()) and exists(select 1 from public.tn_gov_delivery_projects_40 p where p.id=project_id and p.project_status in ('planned','in_progress','at_risk','paused','completed')));
create policy "40 admins manage feedback" on public.tn_gov_delivery_feedback_40 for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()));
grant select on public.tn_gov_delivery_projects_40,public.tn_gov_delivery_milestones_40,public.tn_gov_delivery_expenses_40,public.tn_gov_delivery_updates_40 to anon,authenticated;
grant select,insert on public.tn_gov_delivery_feedback_40 to authenticated;
grant insert (project_id,member_user_id,feedback_type,subject,details) on public.tn_gov_delivery_feedback_40 to authenticated;
grant insert,update,delete on public.tn_gov_delivery_projects_40,public.tn_gov_delivery_milestones_40,public.tn_gov_delivery_expenses_40,public.tn_gov_delivery_updates_40,public.tn_gov_delivery_feedback_40 to authenticated;
