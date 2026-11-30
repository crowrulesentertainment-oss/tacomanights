-- Golden Crow Awards Phase 2 content centers. Run via Supabase migration.
create table if not exists public.gc_newsroom(id uuid primary key default gen_random_uuid(),title text not null,slug text not null unique,summary text not null default '',body text not null default '',category text not null default 'Announcement',status text not null default 'draft' check(status in('draft','review','published','archived')),featured boolean not null default false,published_at timestamptz,author_name text not null default '',created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table if not exists public.gc_community_stories(id uuid primary key default gen_random_uuid(),title text not null,slug text not null unique,summary text not null default '',body text not null default '',subject_name text not null default '',organization text not null default '',permission_confirmed boolean not null default false,status text not null default 'submitted' check(status in('submitted','review','approved','published','declined','archived')),featured boolean not null default false,published_at timestamptz,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table if not exists public.gc_trophy_designs(id uuid primary key default gen_random_uuid(),title text not null,concept text not null default '',design_stage text not null default 'concept' check(design_stage in('concept','review','selected_concept','prototype','production','complete','on_hold')),image_url text not null default '',notes text not null default '',public_visible boolean not null default false,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table if not exists public.gc_governance_docs(id uuid primary key default gen_random_uuid(),title text not null,document_type text not null default 'policy',summary text not null default '',body text not null default '',version_label text not null default 'Draft',status text not null default 'draft' check(status in('draft','review','approved','published','archived')),effective_date date,approved_by text not null default '',published_at timestamptz,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table if not exists public.gc_public_reports(id uuid primary key default gen_random_uuid(),title text not null,report_year integer not null,summary text not null default '',body text not null default '',file_url text not null default '',status text not null default 'draft' check(status in('draft','review','published','archived')),published_at timestamptz,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table if not exists public.gc_timeline_events(id uuid primary key default gen_random_uuid(),event_year integer not null check(event_year between 2027 and 2029),title text not null,description text not null default '',event_date date,status text not null default 'planned' check(status in('planned','in_progress','complete')),public_visible boolean not null default true,sort_order integer not null default 100,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table if not exists public.gc_founders_wall(id uuid primary key default gen_random_uuid(),display_name text not null,organization text not null default '',contribution_type text not null default 'community_support',description text not null default '',permission_confirmed boolean not null default false,status text not null default 'pending' check(status in('pending','approved','published','withdrawn')),sort_order integer not null default 100,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
do $$ declare t text; begin
 foreach t in array array['gc_newsroom','gc_community_stories','gc_trophy_designs','gc_governance_docs','gc_public_reports','gc_timeline_events','gc_founders_wall'] loop
 execute format('alter table public.%I enable row level security',t);
 execute format('revoke all on table public.%I from anon, authenticated',t);
 execute format('grant select on table public.%I to anon, authenticated',t);
 execute format('grant insert, update, delete on table public.%I to authenticated',t);
 execute format('drop policy if exists %I on public.%I',t||'_public_read',t);
 execute format('drop policy if exists %I on public.%I',t||'_admin_read',t);
 execute format('drop policy if exists %I on public.%I',t||'_admin_insert',t);
 execute format('drop policy if exists %I on public.%I',t||'_admin_update',t);
 execute format('drop policy if exists %I on public.%I',t||'_admin_delete',t);
 if t='gc_newsroom' then execute 'create policy gc_newsroom_public_read on public.gc_newsroom for select to anon, authenticated using(status=''published'')';
 elsif t='gc_community_stories' then execute 'create policy gc_community_stories_public_read on public.gc_community_stories for select to anon, authenticated using(status=''published'' and permission_confirmed)';
 elsif t in('gc_trophy_designs','gc_timeline_events') then execute format('create policy %I on public.%I for select to anon, authenticated using(public_visible)',t||'_public_read',t);
 elsif t in('gc_governance_docs','gc_public_reports') then execute format('create policy %I on public.%I for select to anon, authenticated using(status=''published'')',t||'_public_read',t);
 else execute 'create policy gc_founders_wall_public_read on public.gc_founders_wall for select to anon, authenticated using(status=''published'' and permission_confirmed)'; end if;
 execute format('create policy %I on public.%I for select to authenticated using(gc_private.gc_can_view_admin())',t||'_admin_read',t);
 execute format('create policy %I on public.%I for insert to authenticated with check(gc_private.gc_can_edit_admin())',t||'_admin_insert',t);
 execute format('create policy %I on public.%I for update to authenticated using(gc_private.gc_can_edit_admin()) with check(gc_private.gc_can_edit_admin())',t||'_admin_update',t);
 execute format('create policy %I on public.%I for delete to authenticated using(gc_private.gc_can_delete_admin())',t||'_admin_delete',t);
 end loop; end $$;
create index if not exists gc_newsroom_public_idx on public.gc_newsroom(status,published_at desc);
create index if not exists gc_stories_public_idx on public.gc_community_stories(status,created_at desc);
create index if not exists gc_governance_public_idx on public.gc_governance_docs(status,effective_date desc);
create index if not exists gc_reports_public_idx on public.gc_public_reports(status,report_year desc);
create index if not exists gc_timeline_public_idx on public.gc_timeline_events(public_visible,event_year,sort_order);
create index if not exists gc_founders_public_idx on public.gc_founders_wall(status,sort_order);
