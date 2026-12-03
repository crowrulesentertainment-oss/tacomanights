create table if not exists public.tn_partner_joint_initiatives (
 id uuid primary key default gen_random_uuid(),
 collaboration_request_id uuid not null unique references public.tn_partner_collaboration_requests(id) on delete cascade,
 organization_a_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 organization_b_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 title text not null check(char_length(btrim(title)) between 5 and 180),
 summary text not null default '' check(char_length(summary)<=5000),
 status text not null default 'planning' check(status in ('planning','active','on_hold','completed','cancelled')),
 starts_at timestamptz, ends_at timestamptz,
 created_by uuid not null references auth.users(id) on delete restrict,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 check(organization_a_id<>organization_b_id),check(ends_at is null or starts_at is null or ends_at>starts_at)
);
create index if not exists tn_partner_initiatives_org_a_idx on public.tn_partner_joint_initiatives(organization_a_id,status,starts_at);
create index if not exists tn_partner_initiatives_org_b_idx on public.tn_partner_joint_initiatives(organization_b_id,status,starts_at);
create table if not exists public.tn_partner_initiative_tasks (
 id uuid primary key default gen_random_uuid(), initiative_id uuid not null references public.tn_partner_joint_initiatives(id) on delete cascade,
 title text not null check(char_length(btrim(title)) between 3 and 180), description text check(description is null or char_length(description)<=3000),
 status text not null default 'todo' check(status in ('todo','in_progress','blocked','done','cancelled')),
 priority text not null default 'normal' check(priority in ('low','normal','high','urgent')),
 assigned_to uuid references auth.users(id) on delete set null, due_at timestamptz,
 created_by uuid not null references auth.users(id) on delete restrict, completed_at timestamptz,
 created_at timestamptz not null default now(),updated_at timestamptz not null default now()
);
create index if not exists tn_partner_initiative_tasks_board_idx on public.tn_partner_initiative_tasks(initiative_id,status,due_at);
create table if not exists public.tn_partner_initiative_events (
 id uuid primary key default gen_random_uuid(),initiative_id uuid not null references public.tn_partner_joint_initiatives(id) on delete cascade,
 title text not null check(char_length(btrim(title)) between 3 and 180),description text check(description is null or char_length(description)<=3000),
 starts_at timestamptz not null,ends_at timestamptz,timezone text not null default 'America/Los_Angeles',
 venue_name text,venue_address text,virtual_url text check(virtual_url is null or virtual_url ~* '^https://'),
 status text not null default 'proposed' check(status in ('proposed','confirmed','completed','cancelled')),
 created_by uuid not null references auth.users(id) on delete restrict,created_at timestamptz not null default now(),updated_at timestamptz not null default now(),
 check(ends_at is null or ends_at>starts_at)
);
create index if not exists tn_partner_initiative_events_calendar_idx on public.tn_partner_initiative_events(initiative_id,starts_at);
create table if not exists public.tn_partner_initiative_messages (
 id uuid primary key default gen_random_uuid(),initiative_id uuid not null references public.tn_partner_joint_initiatives(id) on delete cascade,
 sender_user_id uuid not null references auth.users(id) on delete restrict,message text not null check(char_length(btrim(message)) between 1 and 5000),created_at timestamptz not null default now()
);
create index if not exists tn_partner_initiative_messages_timeline_idx on public.tn_partner_initiative_messages(initiative_id,created_at desc);
create table if not exists public.tn_partner_initiative_campaigns (
 id uuid primary key default gen_random_uuid(),initiative_id uuid not null references public.tn_partner_joint_initiatives(id) on delete cascade,
 title text not null check(char_length(btrim(title)) between 3 and 180),objective text not null check(char_length(btrim(objective)) between 10 and 3000),
 audience text,key_message text,channels text[] not null default '{}',call_to_action text,destination_url text check(destination_url is null or destination_url ~* '^https://'),
 launch_at timestamptz,end_at timestamptz,status text not null default 'draft' check(status in ('draft','planning','ready','active','completed','cancelled')),
 created_by uuid not null references auth.users(id) on delete restrict,created_at timestamptz not null default now(),updated_at timestamptz not null default now(),
 check(end_at is null or launch_at is null or end_at>launch_at)
);
create index if not exists tn_partner_initiative_campaigns_idx on public.tn_partner_initiative_campaigns(initiative_id,status,launch_at);
create table if not exists public.tn_partner_initiative_outcomes (
 id uuid primary key default gen_random_uuid(),initiative_id uuid not null references public.tn_partner_joint_initiatives(id) on delete cascade,
 metric_name text not null check(char_length(btrim(metric_name)) between 2 and 120),metric_value numeric(16,2) not null check(metric_value>=0),
 metric_unit text not null check(char_length(btrim(metric_unit)) between 1 and 60),notes text check(notes is null or char_length(notes)<=2000),
 measured_at timestamptz not null default now(),reported_by uuid not null references auth.users(id) on delete restrict,created_at timestamptz not null default now()
);
create index if not exists tn_partner_initiative_outcomes_idx on public.tn_partner_initiative_outcomes(initiative_id,measured_at desc);
alter table public.tn_partner_joint_initiatives enable row level security;
alter table public.tn_partner_initiative_tasks enable row level security;
alter table public.tn_partner_initiative_events enable row level security;
alter table public.tn_partner_initiative_messages enable row level security;
alter table public.tn_partner_initiative_campaigns enable row level security;
alter table public.tn_partner_initiative_outcomes enable row level security;
grant select,insert,update on public.tn_partner_joint_initiatives to authenticated;
grant select,insert,update on public.tn_partner_initiative_tasks to authenticated;
grant select,insert,update on public.tn_partner_initiative_events to authenticated;
grant select,insert on public.tn_partner_initiative_messages to authenticated;
grant select,insert,update on public.tn_partner_initiative_campaigns to authenticated;
grant select,insert on public.tn_partner_initiative_outcomes to authenticated;
create policy tn_partner_initiatives_participant_read on public.tn_partner_joint_initiatives for select to authenticated using (public.tn_is_staff() or exists(select 1 from public.tn_partner_members m where m.organization_id in (organization_a_id,organization_b_id) and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_initiatives_create_from_accepted on public.tn_partner_joint_initiatives for insert to authenticated with check (created_by=(select auth.uid()) and status='planning' and exists(select 1 from public.tn_partner_collaboration_requests r where r.id=collaboration_request_id and r.status='accepted' and ((r.from_organization_id=organization_a_id and r.to_organization_id=organization_b_id) or (r.from_organization_id=organization_b_id and r.to_organization_id=organization_a_id)) and exists(select 1 from public.tn_partner_members m where m.organization_id in (r.from_organization_id,r.to_organization_id) and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator'))));
create policy tn_partner_initiatives_participant_update on public.tn_partner_joint_initiatives for update to authenticated using (public.tn_is_staff() or exists(select 1 from public.tn_partner_members m where m.organization_id in (organization_a_id,organization_b_id) and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator'))) with check (public.tn_is_staff() or exists(select 1 from public.tn_partner_members m where m.organization_id in (organization_a_id,organization_b_id) and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')));
create policy tn_partner_initiative_tasks_read on public.tn_partner_initiative_tasks for select to authenticated using (exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in (i.organization_a_id,i.organization_b_id) where i.id=initiative_id and m.user_id=(select auth.uid()) and m.status='active') or public.tn_is_staff());
create policy tn_partner_initiative_tasks_insert on public.tn_partner_initiative_tasks for insert to authenticated with check (created_by=(select auth.uid()) and exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in (i.organization_a_id,i.organization_b_id) where i.id=initiative_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_initiative_tasks_update on public.tn_partner_initiative_tasks for update to authenticated using (public.tn_is_staff() or exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in (i.organization_a_id,i.organization_b_id) where i.id=initiative_id and m.user_id=(select auth.uid()) and m.status='active')) with check (exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in (i.organization_a_id,i.organization_b_id) where i.id=initiative_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_initiative_events_read on public.tn_partner_initiative_events for select to authenticated using (public.tn_is_staff() or exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in (i.organization_a_id,i.organization_b_id) where i.id=initiative_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_initiative_events_insert on public.tn_partner_initiative_events for insert to authenticated with check (created_by=(select auth.uid()) and exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in (i.organization_a_id,i.organization_b_id) where i.id=initiative_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_initiative_events_update on public.tn_partner_initiative_events for update to authenticated using (exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in (i.organization_a_id,i.organization_b_id) where i.id=initiative_id and m.user_id=(select auth.uid()) and m.status='active')) with check (exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in (i.organization_a_id,i.organization_b_id) where i.id=initiative_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_initiative_messages_read on public.tn_partner_initiative_messages for select to authenticated using (exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in (i.organization_a_id,i.organization_b_id) where i.id=initiative_id and m.user_id=(select auth.uid()) and m.status='active') or public.tn_is_staff());
create policy tn_partner_initiative_messages_insert on public.tn_partner_initiative_messages for insert to authenticated with check (sender_user_id=(select auth.uid()) and exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in (i.organization_a_id,i.organization_b_id) where i.id=initiative_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_initiative_campaigns_read on public.tn_partner_initiative_campaigns for select to authenticated using (public.tn_is_staff() or exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in (i.organization_a_id,i.organization_b_id) where i.id=initiative_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_initiative_campaigns_insert on public.tn_partner_initiative_campaigns for insert to authenticated with check (created_by=(select auth.uid()) and exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in (i.organization_a_id,i.organization_b_id) where i.id=initiative_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_initiative_campaigns_update on public.tn_partner_initiative_campaigns for update to authenticated using (exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in (i.organization_a_id,i.organization_b_id) where i.id=initiative_id and m.user_id=(select auth.uid()) and m.status='active')) with check (exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in (i.organization_a_id,i.organization_b_id) where i.id=initiative_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_initiative_outcomes_read on public.tn_partner_initiative_outcomes for select to authenticated using (public.tn_is_staff() or exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in (i.organization_a_id,i.organization_b_id) where i.id=initiative_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_initiative_outcomes_insert on public.tn_partner_initiative_outcomes for insert to authenticated with check (reported_by=(select auth.uid()) and exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in (i.organization_a_id,i.organization_b_id) where i.id=initiative_id and m.user_id=(select auth.uid()) and m.status='active'));
