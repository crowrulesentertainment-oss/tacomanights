-- Tacoma Nights Mission Control foundation
-- REVIEW THIS MIGRATION AGAINST THE EXISTING SHARED PROJECT BEFORE APPLYING.
-- This file is committed for review only; it has NOT been applied to Supabase.
-- All objects use the tn_ prefix and do not alter existing CrowRules tables.

create table if not exists public.tn_team_members (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete cascade,
  display_name text not null,
  role text not null check (role in (
    'network_admin','executive_director','managing_producer','show_producer',
    'host','editor','editorial_reviewer','broadcast_operator',
    'community_manager','community_moderator','partnership_manager',
    'awards_coordinator','analyst'
  )),
  status text not null default 'pending' check (status in ('pending','active','suspended','inactive')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.tn_shows (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  title text not null,
  host_display text,
  summary text,
  status text not null default 'draft' check (status in ('draft','active','archived')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.tn_seasons (
  id uuid primary key default gen_random_uuid(),
  show_id uuid not null references public.tn_shows(id) on delete restrict,
  season_number integer not null check (season_number > 0),
  title text,
  status text not null default 'planning' check (status in ('planning','active','completed','archived')),
  premiere_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(show_id, season_number)
);

create table if not exists public.tn_episodes (
  id uuid primary key default gen_random_uuid(),
  show_id uuid not null references public.tn_shows(id) on delete restrict,
  season_id uuid references public.tn_seasons(id) on delete set null,
  episode_number integer check (episode_number is null or episode_number > 0),
  title text not null,
  summary text,
  status text not null default 'concept' check (status in ('concept','development','preproduction','recording','postproduction','review','scheduled','published','archived')),
  release_at timestamptz,
  producer_id uuid references public.tn_team_members(id) on delete set null,
  host_id uuid references public.tn_team_members(id) on delete set null,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.tn_productions (
  id uuid primary key default gen_random_uuid(),
  episode_id uuid not null unique references public.tn_episodes(id) on delete cascade,
  stage text not null default 'development' check (stage in ('development','preproduction','recording','postproduction','final_review','complete','blocked')),
  creative_brief jsonb not null default '{}'::jsonb,
  run_of_show jsonb not null default '[]'::jsonb,
  internal_notes text,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.tn_production_tasks (
  id uuid primary key default gen_random_uuid(),
  production_id uuid not null references public.tn_productions(id) on delete cascade,
  title text not null,
  description text,
  status text not null default 'backlog' check (status in ('backlog','ready','in_progress','review','approved','complete','blocked','cancelled')),
  priority text not null default 'normal' check (priority in ('low','normal','high','urgent')),
  assigned_to uuid references public.tn_team_members(id) on delete set null,
  due_at timestamptz,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.tn_approvals (
  id uuid primary key default gen_random_uuid(),
  episode_id uuid not null references public.tn_episodes(id) on delete cascade,
  approval_type text not null check (approval_type in ('greenlight','editorial','final_cut','publication')),
  status text not null default 'pending' check (status in ('pending','approved','changes_requested','declined','cancelled')),
  requested_by uuid references auth.users(id) on delete set null,
  reviewer_id uuid references tn_team_members(id) on delete set null,
  decision_note text,
  decided_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.tn_audit_log (
  id bigint generated always as identity primary key,
  actor_user_id uuid references auth.users(id) on delete set null,
  action text not null,
  entity_type text not null,
  entity_id uuid,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.tn_notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  body text,
  href text,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists tn_seasons_show_idx on public.tn_seasons(show_id);
create index if not exists tn_episodes_show_season_idx on public.tn_episodes(show_id, season_id);
create index if not exists tn_episodes_status_release_idx on public.tn_episodes(status, release_at);
create index if not exists tn_tasks_assignee_status_idx on public.tn_production_tasks(assigned_to, status);
create index if not exists tn_tasks_production_idx on public.tn_production_tasks(production_id);
create index if not exists tn_approvals_episode_status_idx on public.tn_approvals(episode_id, status);
create index if not exists tn_audit_created_idx on public.tn_audit_log(created_at desc);
create index if not exists tn_notifications_user_created_idx on public.tn_notifications(user_id, created_at desc);

create or replace function public.tn_set_updated_at()
returns trigger language plpgsql set search_path = public
as $$ begin new.updated_at = now(); return new; end; $$;

do $$ declare t text; begin
  foreach t in array array['tn_team_members','tn_shows','tn_seasons','tn_episodes','tn_productions','tn_production_tasks'] loop
    execute format('drop trigger if exists %I on public.%I', t || '_updated_at', t);
    execute format('create trigger %I before update on public.%I for each row execute function public.tn_set_updated_at()', t || '_updated_at', t);
  end loop;
end $$;

create or replace function public.tn_is_active_team_member()
returns boolean language sql stable security definer
set search_path = public, auth
set row_security = off
as $$
  select exists (
    select 1 from public.tn_team_members
    where user_id = auth.uid() and status = 'active'
  );
$$;

create or replace function public.tn_has_role(allowed_roles text[])
returns boolean language sql stable security definer
set search_path = public, auth
set row_security = off
as $$
  select exists (
    select 1 from public.tn_team_members
    where user_id = auth.uid() and status = 'active' and role = any(allowed_roles)
  );
$$;

alter table public.tn_team_members enable row level security;
alter table public.tn_shows enable row level security;
alter table public.tn_seasons enable row level security;
alter table public.tn_episodes enable row level security;
alter table public.tn_productions enable row level security;
alter table public.tn_production_tasks enable row level security;
alter table public.tn_approvals enable row level security;
alter table public.tn_audit_log enable row level security;
alter table public.tn_notifications enable row level security;

drop policy if exists tn_team_members_read_self_or_admin on public.tn_team_members;
create policy tn_team_members_read_self_or_admin on public.tn_team_members
for select to authenticated
using (user_id = auth.uid() or public.tn_has_role(array['network_admin','executive_director']));

drop policy if exists tn_team_members_admin_insert on public.tn_team_members;
create policy tn_team_members_admin_insert on public.tn_team_members
for insert to authenticated with check (public.tn_has_role(array['network_admin']));
drop policy if exists tn_team_members_admin_update on public.tn_team_members;
create policy tn_team_members_admin_update on public.tn_team_members
for update to authenticated using (public.tn_has_role(array['network_admin']))
with check (public.tn_has_role(array['network_admin']));

drop policy if exists tn_shows_public_read_active on public.tn_shows;
create policy tn_shows_public_read_active on public.tn_shows
for select to anon, authenticated using (status = 'active');

drop policy if exists tn_shows_team_read_all on public.tn_shows;
create policy tn_shows_team_read_all on public.tn_shows
for select to authenticated using (public.tn_is_active_team_member());

drop policy if exists tn_shows_producer_insert on public.tn_shows;
create policy tn_shows_producer_insert on public.tn_shows
for insert to authenticated with check (public.tn_has_role(array['network_admin','executive_director','managing_producer']));
drop policy if exists tn_shows_producer_update on public.tn_shows;
create policy tn_shows_producer_update on public.tn_shows
for update to authenticated using (public.tn_has_role(array['network_admin','executive_director','managing_producer']))
with check (public.tn_has_role(array['network_admin','executive_director','managing_producer']));

drop policy if exists tn_seasons_public_read_active on public.tn_seasons;
create policy tn_seasons_public_read_active on public.tn_seasons
for select to anon, authenticated using (status = 'active');

drop policy if exists tn_seasons_team_read_all on public.tn_seasons;
create policy tn_seasons_team_read_all on public.tn_seasons
for select to authenticated using (public.tn_is_active_team_member());

drop policy if exists tn_seasons_producer_insert on public.tn_seasons;
create policy tn_seasons_producer_insert on public.tn_seasons
for insert to authenticated with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']));
drop policy if exists tn_seasons_producer_update on public.tn_seasons;
create policy tn_seasons_producer_update on public.tn_seasons
for update to authenticated using (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']))
with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']));

drop policy if exists tn_episodes_public_read_published on public.tn_episodes;
create policy tn_episodes_public_read_published on public.tn_episodes
for select to anon, authenticated using (status = 'published');

drop policy if exists tn_episodes_team_read_all on public.tn_episodes;
create policy tn_episodes_team_read_all on public.tn_episodes
for select to authenticated using (public.tn_is_active_team_member());

drop policy if exists tn_episodes_producer_insert on public.tn_episodes;
create policy tn_episodes_producer_insert on public.tn_episodes
for insert to authenticated with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']));
drop policy if exists tn_episodes_producer_update on public.tn_episodes;
create policy tn_episodes_producer_update on public.tn_episodes
for update to authenticated using (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']))
with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']));

drop policy if exists tn_productions_team_access on public.tn_productions;
create policy tn_productions_team_access on public.tn_productions
for select to authenticated using (public.tn_is_active_team_member());

drop policy if exists tn_productions_producer_insert on public.tn_productions;
create policy tn_productions_producer_insert on public.tn_productions
for insert to authenticated with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']));
drop policy if exists tn_productions_producer_update on public.tn_productions;
create policy tn_productions_producer_update on public.tn_productions
for update to authenticated using (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']))
with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']));

drop policy if exists tn_tasks_team_read on public.tn_production_tasks;
create policy tn_tasks_team_read on public.tn_production_tasks
for select to authenticated using (public.tn_is_active_team_member());

drop policy if exists tn_tasks_team_update on public.tn_production_tasks;
create policy tn_tasks_team_update on public.tn_production_tasks
for update to authenticated
using (public.tn_is_active_team_member())
with check (public.tn_is_active_team_member());

drop policy if exists tn_tasks_producer_insert on public.tn_production_tasks;
create policy tn_tasks_producer_insert on public.tn_production_tasks
for insert to authenticated
with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']));

drop policy if exists tn_approvals_team_read on public.tn_approvals;
create policy tn_approvals_team_read on public.tn_approvals
for select to authenticated using (public.tn_is_active_team_member());

drop policy if exists tn_approvals_reviewer_manage on public.tn_approvals;
create policy tn_approvals_reviewer_manage on public.tn_approvals
for update to authenticated
using (public.tn_has_role(array['network_admin','executive_director','managing_producer','editorial_reviewer']))
with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','editorial_reviewer']));

drop policy if exists tn_approvals_producer_insert on public.tn_approvals;
create policy tn_approvals_producer_insert on public.tn_approvals
for insert to authenticated
with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']));

drop policy if exists tn_audit_log_admin_read on public.tn_audit_log;
create policy tn_audit_log_admin_read on public.tn_audit_log
for select to authenticated using (public.tn_has_role(array['network_admin','executive_director']));

drop policy if exists tn_notifications_own_read on public.tn_notifications;
create policy tn_notifications_own_read on public.tn_notifications
for select to authenticated using (user_id = auth.uid());

drop policy if exists tn_notifications_own_update on public.tn_notifications;
create policy tn_notifications_own_update on public.tn_notifications
for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

grant select on public.tn_shows, public.tn_seasons, public.tn_episodes to anon;
grant select, insert, update on public.tn_team_members, public.tn_shows, public.tn_seasons, public.tn_episodes,
  public.tn_productions, public.tn_production_tasks, public.tn_approvals, public.tn_notifications to authenticated;
grant select on public.tn_audit_log to authenticated;
grant execute on function public.tn_is_active_team_member() to authenticated;
grant execute on function public.tn_has_role(text[]) to authenticated;

-- Initial administrator provisioning is intentionally manual:
-- 1) Create/confirm the user's Supabase Auth account.
-- 2) Review the auth.users UUID in the Supabase dashboard.
-- 3) Insert a tn_team_members row with role='network_admin' and status='active'.
-- Do not expose service-role credentials or grant self-service admin registration.
