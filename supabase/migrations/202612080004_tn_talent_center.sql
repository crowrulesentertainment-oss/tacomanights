-- Tacoma Nights Talent & Creator Management
-- Review against the shared CrowRules Supabase project before applying.
-- Apply after migrations 001–003. This migration is committed for review only.
-- Do not use application self-reported guardian consent as proof of verification.

create table if not exists public.tn_talent_profiles (
  id uuid primary key default gen_random_uuid(),
  team_member_id uuid not null unique references public.tn_team_members(id) on delete cascade,
  public_display_name text,
  bio text,
  skills text[] not null default '{}',
  show_interests text[] not null default '{}',
  availability jsonb not null default '{}'::jsonb,
  volunteer_acknowledged boolean not null default false,
  profile_visibility text not null default 'private' check (profile_visibility in ('private','internal','public')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.tn_talent_applications (
  id uuid primary key default gen_random_uuid(),
  applicant_name text not null,
  applicant_email text not null,
  role_interest text not null,
  show_interests text[] not null default '{}',
  experience_summary text,
  portfolio_url text,
  availability jsonb not null default '{}'::jsonb,
  applicant_is_under_18 boolean not null default false,
  guardian_contact_name text,
  guardian_contact_email text,
  guardian_consent_verified boolean not null default false,
  privacy_acknowledged boolean not null default false,
  status text not null default 'received' check (status in ('received','reviewing','interview','accepted','declined','withdrawn')),
  reviewer_id uuid references public.tn_team_members(id) on delete set null,
  review_notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (portfolio_url is null or portfolio_url ~* '^https?://')
);

create table if not exists public.tn_talent_onboarding (
  id uuid primary key default gen_random_uuid(),
  team_member_id uuid not null unique references public.tn_team_members(id) on delete cascade,
  checklist jsonb not null default '{"agreement":false,"role_orientation":false,"show_orientation":false,"production_training":false,"communications_setup":false}'::jsonb,
  onboarding_status text not null default 'not_started' check (onboarding_status in ('not_started','in_progress','complete','paused')),
  assigned_to uuid references public.tn_team_members(id) on delete set null,
  notes text,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists tn_talent_applications_status_created_idx on public.tn_talent_applications(status,created_at desc);
create index if not exists tn_talent_profiles_visibility_idx on public.tn_talent_profiles(profile_visibility);
create index if not exists tn_talent_onboarding_status_idx on public.tn_talent_onboarding(onboarding_status);

drop trigger if exists tn_talent_profiles_updated_at on public.tn_talent_profiles;
create trigger tn_talent_profiles_updated_at before update on public.tn_talent_profiles
for each row execute function public.tn_set_updated_at();
drop trigger if exists tn_talent_applications_updated_at on public.tn_talent_applications;
create trigger tn_talent_applications_updated_at before update on public.tn_talent_applications
for each row execute function public.tn_set_updated_at();
drop trigger if exists tn_talent_onboarding_updated_at on public.tn_talent_onboarding;
create trigger tn_talent_onboarding_updated_at before update on public.tn_talent_onboarding
for each row execute function public.tn_set_updated_at();

alter table public.tn_talent_profiles enable row level security;
alter table public.tn_talent_applications enable row level security;
alter table public.tn_talent_onboarding enable row level security;

-- Talent managers may see the roster, but ordinary members retain self-only access.
drop policy if exists tn_team_members_talent_read on public.tn_team_members;
create policy tn_team_members_talent_read on public.tn_team_members
for select to authenticated using (
  public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer','partnership_manager'])
);

drop policy if exists tn_talent_profiles_team_read on public.tn_talent_profiles;
create policy tn_talent_profiles_team_read on public.tn_talent_profiles
for select to authenticated using (public.tn_is_active_team_member());
drop policy if exists tn_talent_profiles_manager_write on public.tn_talent_profiles;
create policy tn_talent_profiles_manager_write on public.tn_talent_profiles
for all to authenticated
using (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']))
with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']));

-- Public applications may be submitted, but never publicly listed or read.
drop policy if exists tn_talent_applications_public_submit on public.tn_talent_applications;
create policy tn_talent_applications_public_submit on public.tn_talent_applications
for insert to anon, authenticated with check (
  privacy_acknowledged = true
  and length(trim(applicant_name)) between 2 and 120
  and length(trim(applicant_email)) between 5 and 254
);
drop policy if exists tn_talent_applications_manager_read on public.tn_talent_applications;
create policy tn_talent_applications_manager_read on public.tn_talent_applications
for select to authenticated using (
  public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer'])
);
drop policy if exists tn_talent_applications_manager_update on public.tn_talent_applications;
create policy tn_talent_applications_manager_update on public.tn_talent_applications
for update to authenticated using (
  public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer'])
) with check (
  public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer'])
);

drop policy if exists tn_talent_onboarding_team_read on public.tn_talent_onboarding;
create policy tn_talent_onboarding_team_read on public.tn_talent_onboarding
for select to authenticated using (public.tn_is_active_team_member());
drop policy if exists tn_talent_onboarding_manager_write on public.tn_talent_onboarding;
create policy tn_talent_onboarding_manager_write on public.tn_talent_onboarding
for all to authenticated
using (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']))
with check (public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer']));

grant select,insert,update on public.tn_talent_profiles to authenticated;
grant insert on public.tn_talent_applications to anon,authenticated;
grant select,update on public.tn_talent_applications to authenticated;
grant select,insert,update on public.tn_talent_onboarding to authenticated;

-- Youth safeguards: applications do not authorize direct contact with a minor.
-- A designated manager must verify guardian consent and safeguarding steps outside
-- this self-attestation before scheduling interviews, sharing meeting links or onboarding.
