-- Tacoma Nights Mission Control: Episode Workspace expansion
-- Apply only AFTER 202612080001_tn_mission_control_foundation.sql has been reviewed and applied.
-- No existing CrowRules tables are modified.

insert into public.tn_shows (slug,title,host_display,summary,status) values
('peoples-perspective','The People''s Perspective','With the People','Community voices, local questions and the stories that matter across the 253.','active'),
('teenager-perspective','The Teenager Perspective','Triton Peterson','A youth-centered perspective on life, culture and the next generation.','active'),
('cool-perspective','The Cool Perspective','JonCool','People, culture, creativity and the things worth talking about.','active'),
('weekly-lineup-beyond-scoreboard','The Weekly Lineup: Beyond the Scoreboard','Kenneth WarnerShook','Local sports, teams, athletes and the people behind the scoreboard.','active')
on conflict (slug) do update set title=excluded.title,host_display=excluded.host_display,summary=excluded.summary,status='active';

insert into public.tn_seasons (show_id,season_number,title,status,premiere_at)
select id,2,'Season 2','planning','2027-01-15 19:00:00-08'
from public.tn_shows
where slug in ('peoples-perspective','teenager-perspective','cool-perspective','weekly-lineup-beyond-scoreboard')
on conflict (show_id,season_number) do nothing;

create table if not exists public.tn_episode_scripts (
  id uuid primary key default gen_random_uuid(),
  episode_id uuid not null references public.tn_episodes(id) on delete cascade,
  version_number integer not null default 1 check(version_number > 0),
  title text not null default 'Working script',
  body text not null default '',
  status text not null default 'draft' check(status in ('draft','in_review','approved','superseded')),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(episode_id,version_number)
);

create table if not exists public.tn_episode_assets (
  id uuid primary key default gen_random_uuid(),
  episode_id uuid not null references public.tn_episodes(id) on delete cascade,
  asset_name text not null,
  asset_type text not null default 'other' check(asset_type in ('video','audio','image','document','thumbnail','final_export','other')),
  storage_path text,
  source_url text,
  rights_status text not null default 'unverified' check(rights_status in ('unverified','original','licensed','permission_granted','public_domain','restricted','expired')),
  rights_notes text,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  check (storage_path is null or source_url is null)
);

create index if not exists tn_scripts_episode_version_idx on public.tn_episode_scripts(episode_id,version_number desc);
create index if not exists tn_assets_episode_created_idx on public.tn_episode_assets(episode_id,created_at desc);

create trigger tn_episode_scripts_updated_at before update on public.tn_episode_scripts
for each row execute function public.tn_set_updated_at();

alter table public.tn_episode_scripts enable row level security;
alter table public.tn_episode_assets enable row level security;

drop policy if exists tn_scripts_team_read on public.tn_episode_scripts;
create policy tn_scripts_team_read on public.tn_episode_scripts
for select to authenticated using (public.tn_is_active_team_member());

drop policy if exists tn_scripts_editor_insert on public.tn_episode_scripts;
create policy tn_scripts_editor_insert on public.tn_episode_scripts
for insert to authenticated with check (
  public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','editor'])
);

drop policy if exists tn_scripts_editor_update on public.tn_episode_scripts;
create policy tn_scripts_editor_update on public.tn_episode_scripts
for update to authenticated
using (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','editor']))
with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','editor']));

drop policy if exists tn_assets_team_read on public.tn_episode_assets;
create policy tn_assets_team_read on public.tn_episode_assets
for select to authenticated using (public.tn_is_active_team_member());

drop policy if exists tn_assets_producer_insert on public.tn_episode_assets;
create policy tn_assets_producer_insert on public.tn_episode_assets
for insert to authenticated with check (
  public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','editor'])
);

drop policy if exists tn_assets_producer_update on public.tn_episode_assets;
create policy tn_assets_producer_update on public.tn_episode_assets
for update to authenticated
using (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','editor']))
with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','editor']));

grant select,insert,update on public.tn_episode_scripts,public.tn_episode_assets to authenticated;
