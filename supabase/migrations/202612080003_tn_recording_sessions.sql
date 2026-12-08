-- Tacoma Nights Recording Session Manager
-- Review against the shared CrowRules Supabase project before applying.
-- Apply after 202612080001 and 202612080002. Not applied automatically.

create table if not exists public.tn_recording_sessions (
  id uuid primary key default gen_random_uuid(),
  episode_id uuid not null references public.tn_episodes(id) on delete cascade,
  title text not null,
  session_type text not null default 'recording' check (session_type in ('recording','interview','rehearsal','pickup','remote_guest','production_meeting')),
  status text not null default 'planned' check (status in ('planned','confirmed','in_progress','completed','cancelled','rescheduled')),
  starts_at timestamptz not null,
  ends_at timestamptz,
  location_mode text not null default 'remote' check (location_mode in ('studio','on_location','remote','hybrid')),
  location_details text,
  remote_url text,
  equipment_checklist jsonb not null default '[]'::jsonb,
  session_notes text,
  attendance_notes text,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at is null or ends_at > starts_at),
  check (remote_url is null or remote_url ~* '^https?://')
);

create table if not exists public.tn_recording_session_participants (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.tn_recording_sessions(id) on delete cascade,
  display_name text not null,
  participation_role text not null default 'guest' check (participation_role in ('host','co_host','guest','producer','crew','interviewer')),
  team_member_id uuid references public.tn_team_members(id) on delete set null,
  attendance_status text not null default 'invited' check (attendance_status in ('invited','confirmed','attended','absent','excused')),
  notes text,
  created_at timestamptz not null default now()
);

create index if not exists tn_sessions_episode_start_idx on public.tn_recording_sessions(episode_id,starts_at);
create index if not exists tn_sessions_status_start_idx on public.tn_recording_sessions(status,starts_at);
create index if not exists tn_session_participants_session_idx on public.tn_recording_session_participants(session_id);

drop trigger if exists tn_recording_sessions_updated_at on public.tn_recording_sessions;
create trigger tn_recording_sessions_updated_at before update on public.tn_recording_sessions
for each row execute function public.tn_set_updated_at();

alter table public.tn_recording_sessions enable row level security;
alter table public.tn_recording_session_participants enable row level security;

drop policy if exists tn_sessions_team_read on public.tn_recording_sessions;
create policy tn_sessions_team_read on public.tn_recording_sessions
for select to authenticated using (public.tn_is_active_team_member());
drop policy if exists tn_sessions_producer_insert on public.tn_recording_sessions;
create policy tn_sessions_producer_insert on public.tn_recording_sessions
for insert to authenticated with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']));
drop policy if exists tn_sessions_producer_update on public.tn_recording_sessions;
create policy tn_sessions_producer_update on public.tn_recording_sessions
for update to authenticated using (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']))
with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']));

drop policy if exists tn_session_participants_team_read on public.tn_recording_session_participants;
create policy tn_session_participants_team_read on public.tn_recording_session_participants
for select to authenticated using (public.tn_is_active_team_member());
drop policy if exists tn_session_participants_producer_insert on public.tn_recording_session_participants;
create policy tn_session_participants_producer_insert on public.tn_recording_session_participants
for insert to authenticated with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']));
drop policy if exists tn_session_participants_producer_update on public.tn_recording_session_participants;
create policy tn_session_participants_producer_update on public.tn_recording_session_participants
for update to authenticated using (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']))
with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']));
drop policy if exists tn_session_participants_producer_delete on public.tn_recording_session_participants;
create policy tn_session_participants_producer_delete on public.tn_recording_session_participants
for delete to authenticated using (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']));

grant select,insert,update on public.tn_recording_sessions to authenticated;
grant select,insert,update,delete on public.tn_recording_session_participants to authenticated;
