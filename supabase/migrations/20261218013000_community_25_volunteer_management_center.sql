-- Community 25.0: Volunteer Management Center
create table if not exists public.community_volunteer_profiles (
 user_id uuid primary key references auth.users(id) on delete cascade,
 skills text[] not null default '{}',
 interests text[] not null default '{}',
 availability text[] not null default '{}',
 preferred_regions text[] not null default '{}',
 about text not null default '',
 public_recognition_opt_in boolean not null default false,
 updated_at timestamptz not null default now(),
 constraint community_volunteer_profiles_about_length check (char_length(about) <= 1200)
);
alter table public.community_volunteer_profiles enable row level security;
create policy "Volunteers manage own volunteer profile" on public.community_volunteer_profiles for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "Admins review volunteer profiles" on public.community_volunteer_profiles for select to authenticated using ((select public.crowrules_is_admin()));

create table if not exists public.community_volunteer_service_hours (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 opportunity_id uuid references public.community_opportunities(id) on delete set null,
 shift_id uuid references public.community_volunteer_shifts(id) on delete set null,
 service_date date not null,
 hours numeric(5,2) not null check (hours > 0 and hours <= 24),
 activity text not null check (char_length(activity) between 3 and 500),
 reflection text not null default '' check (char_length(reflection) <= 1200),
 status text not null default 'pending' check (status in ('pending','approved','rejected')),
 reviewed_by uuid references auth.users(id) on delete set null,
 reviewed_at timestamptz,
 review_note text not null default '' check (char_length(review_note) <= 500),
 created_at timestamptz not null default now(),
 constraint volunteer_hours_review_consistency check ((status = 'pending' and reviewed_by is null and reviewed_at is null) or (status <> 'pending' and reviewed_by is not null and reviewed_at is not null))
);
create index if not exists community_volunteer_hours_user_status_idx on public.community_volunteer_service_hours(user_id,status,service_date desc);
alter table public.community_volunteer_service_hours enable row level security;
create policy "Volunteers submit own service hours" on public.community_volunteer_service_hours for insert to authenticated with check ((select auth.uid()) = user_id and status = 'pending' and reviewed_by is null and reviewed_at is null);
create policy "Volunteers view own service hours" on public.community_volunteer_service_hours for select to authenticated using ((select auth.uid()) = user_id or (select public.crowrules_is_admin()));
create policy "Admins review service hours" on public.community_volunteer_service_hours for update to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()) and reviewed_by = (select auth.uid()) and reviewed_at is not null);

create table if not exists public.community_volunteer_teams (
 id uuid primary key default gen_random_uuid(),
 name text not null check (char_length(name) between 3 and 90),
 description text not null default '' check (char_length(description) <= 1000),
 region text not null default 'Tacoma / Pierce County',
 team_lead uuid references auth.users(id) on delete set null,
 is_published boolean not null default true,
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now()
);
alter table public.community_volunteer_teams enable row level security;
create policy "Members view published volunteer teams" on public.community_volunteer_teams for select to authenticated using (is_published or created_by = (select auth.uid()) or (select public.crowrules_is_admin()));
create policy "Admins manage volunteer teams" on public.community_volunteer_teams for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()) and created_by = (select auth.uid()));

create table if not exists public.community_volunteer_team_members (
 team_id uuid not null references public.community_volunteer_teams(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 member_role text not null default 'member' check (member_role in ('member','lead')),
 joined_at timestamptz not null default now(),
 primary key(team_id,user_id)
);
alter table public.community_volunteer_team_members enable row level security;
create policy "Members view volunteer team roster" on public.community_volunteer_team_members for select to authenticated using (user_id = (select auth.uid()) or exists (select 1 from public.community_volunteer_teams t where t.id = team_id and (t.team_lead = (select auth.uid()) or t.created_by = (select auth.uid()))) or (select public.crowrules_is_admin()));
create policy "Members join published volunteer teams" on public.community_volunteer_team_members for insert to authenticated with check (user_id = (select auth.uid()) and member_role = 'member' and exists(select 1 from public.community_volunteer_teams t where t.id = team_id and t.is_published));
create policy "Members leave own volunteer teams" on public.community_volunteer_team_members for delete to authenticated using (user_id = (select auth.uid()) and member_role = 'member');

alter table public.community_volunteer_shifts add column if not exists team_id uuid references public.community_volunteer_teams(id) on delete set null;
create index if not exists community_volunteer_shifts_team_idx on public.community_volunteer_shifts(team_id,starts_at);

create table if not exists public.community_volunteer_recognition (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 recognition_type text not null check (recognition_type in ('milestone','teamwork','community_impact','leadership','special_thanks')),
 title text not null check (char_length(title) between 3 and 120),
 message text not null default '' check (char_length(message) <= 700),
 milestone_hours numeric(7,2),
 is_published boolean not null default false,
 awarded_by uuid not null references auth.users(id),
 awarded_at timestamptz not null default now()
);
create index if not exists community_volunteer_recognition_user_idx on public.community_volunteer_recognition(user_id,awarded_at desc);
alter table public.community_volunteer_recognition enable row level security;
create policy "Members view published volunteer recognition" on public.community_volunteer_recognition for select to authenticated using (is_published or user_id = (select auth.uid()) or (select public.crowrules_is_admin()));
create policy "Admins manage volunteer recognition" on public.community_volunteer_recognition for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()) and awarded_by = (select auth.uid()));

grant select, insert, update on public.community_volunteer_profiles to authenticated;
grant select, insert, update on public.community_volunteer_service_hours to authenticated;
grant select, insert, delete on public.community_volunteer_teams to authenticated;
grant select, insert, delete on public.community_volunteer_team_members to authenticated;
grant select, insert, update, delete on public.community_volunteer_recognition to authenticated;
