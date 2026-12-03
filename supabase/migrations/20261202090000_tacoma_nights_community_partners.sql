-- Tacoma Nights Community Partners foundation.
-- Additive migration: reuses existing Auth, tn_memberships, tn_is_staff(), and production episodes.
-- Public pages can read only approved/published partner material. Applications and partner workspaces stay private.

create table if not exists public.tn_community_partners (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$'),
  organization_name text not null,
  category text not null,
  mission text not null default '',
  description text not null default '',
  website_url text,
  public_email text,
  public_phone text,
  service_areas text[] not null default '{}',
  logo_path text,
  cover_path text,
  status text not null default 'pending' check (status in ('pending','approved','featured','inactive')),
  is_published boolean not null default false,
  featured_until timestamptz,
  approved_at timestamptz,
  approved_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint tn_cp_website_https check (website_url is null or website_url ~* '^https://'),
  constraint tn_cp_email_shape check (public_email is null or public_email ~* '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$')
);

create table if not exists public.tn_community_partner_applications (
  id uuid primary key default gen_random_uuid(),
  organization_name text not null,
  category text not null,
  contact_name text not null,
  contact_email text not null,
  contact_phone text,
  website_url text,
  mission text not null,
  community_served text not null default '',
  partnership_goals text not null,
  interests text[] not null default '{}',
  status text not null default 'received' check (status in ('received','reviewing','needs_info','approved','declined')),
  review_notes text,
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  partner_id uuid references public.tn_community_partners(id) on delete set null,
  created_at timestamptz not null default now(),
  constraint tn_cp_app_website_https check (website_url is null or website_url ~* '^https://')
);

create table if not exists public.tn_community_partner_members (
  id uuid primary key default gen_random_uuid(),
  partner_id uuid not null references public.tn_community_partners(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  member_role text not null default 'manager' check (member_role in ('manager','editor','contributor')),
  invited_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  unique (partner_id,user_id)
);

create table if not exists public.tn_community_partner_stories (
  id uuid primary key default gen_random_uuid(),
  partner_id uuid not null references public.tn_community_partners(id) on delete cascade,
  title text not null,
  summary text not null,
  story_body text not null default '',
  story_type text not null default 'community_story' check (story_type in ('community_story','program_update','impact','volunteer','fundraiser','other')),
  media_urls text[] not null default '{}',
  status text not null default 'submitted' check (status in ('draft','submitted','reviewing','needs_info','approved','scheduled','published','declined','archived')),
  editorial_notes text,
  production_status text not null default 'not_considered' check (production_status in ('not_considered','considering','assigned','recorded','aired')),
  production_episode_id uuid references public.tn_production_episodes(id) on delete set null,
  submitted_by uuid not null default auth.uid() references auth.users(id) on delete restrict,
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  published_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.tn_community_partner_events (
  id uuid primary key default gen_random_uuid(),
  partner_id uuid not null references public.tn_community_partners(id) on delete cascade,
  title text not null,
  description text not null default '',
  starts_at timestamptz not null,
  ends_at timestamptz,
  venue_name text,
  venue_address text,
  registration_url text,
  status text not null default 'submitted' check (status in ('submitted','reviewing','approved','published','declined','cancelled','archived')),
  submitted_by uuid not null default auth.uid() references auth.users(id) on delete restrict,
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint tn_cp_event_dates check (ends_at is null or ends_at >= starts_at),
  constraint tn_cp_event_registration_https check (registration_url is null or registration_url ~* '^https://')
);

create table if not exists public.tn_community_partner_interviews (
  id uuid primary key default gen_random_uuid(),
  partner_id uuid not null references public.tn_community_partners(id) on delete cascade,
  requested_by uuid not null default auth.uid() references auth.users(id) on delete restrict,
  contact_name text not null,
  contact_email text not null,
  proposed_topic text not null,
  availability text not null default '',
  status text not null default 'requested' check (status in ('requested','reviewing','contacted','scheduled','completed','declined','cancelled')),
  production_episode_id uuid references public.tn_production_episodes(id) on delete set null,
  producer_notes text,
  scheduled_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.tn_community_partner_activity (
  id uuid primary key default gen_random_uuid(),
  partner_id uuid references public.tn_community_partners(id) on delete set null,
  application_id uuid references public.tn_community_partner_applications(id) on delete set null,
  actor_id uuid references auth.users(id) on delete set null,
  action text not null,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists tn_cp_public_directory_idx on public.tn_community_partners(status,is_published,organization_name);
create index if not exists tn_cp_app_review_idx on public.tn_community_partner_applications(status,created_at desc);
create index if not exists tn_cp_member_user_idx on public.tn_community_partner_members(user_id,partner_id);
create index if not exists tn_cp_story_partner_idx on public.tn_community_partner_stories(partner_id,status,created_at desc);
create index if not exists tn_cp_story_production_idx on public.tn_community_partner_stories(production_status,production_episode_id);
create index if not exists tn_cp_event_public_idx on public.tn_community_partner_events(status,starts_at);
create index if not exists tn_cp_interview_partner_idx on public.tn_community_partner_interviews(partner_id,status,created_at desc);

create or replace function public.tn_is_community_partner_member(p_partner_id uuid)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select auth.uid() is not null and exists (
    select 1 from public.tn_community_partner_members m
    where m.partner_id = p_partner_id and m.user_id = auth.uid()
  );
$$;
revoke all on function public.tn_is_community_partner_member(uuid) from public, anon;
grant execute on function public.tn_is_community_partner_member(uuid) to authenticated;

alter table public.tn_community_partners enable row level security;
alter table public.tn_community_partner_applications enable row level security;
alter table public.tn_community_partner_members enable row level security;
alter table public.tn_community_partner_stories enable row level security;
alter table public.tn_community_partner_events enable row level security;
alter table public.tn_community_partner_interviews enable row level security;
alter table public.tn_community_partner_activity enable row level security;

drop policy if exists "tn cp public published directory" on public.tn_community_partners;
create policy "tn cp public published directory" on public.tn_community_partners
for select to anon,authenticated using (status in ('approved','featured') and is_published = true);
drop policy if exists "tn cp member read own org" on public.tn_community_partners;
create policy "tn cp member read own org" on public.tn_community_partners
for select to authenticated using (public.tn_is_community_partner_member(id));
drop policy if exists "tn cp staff manage orgs" on public.tn_community_partners;
create policy "tn cp staff manage orgs" on public.tn_community_partners
for all to authenticated using (public.tn_is_staff()) with check (public.tn_is_staff());
drop policy if exists "tn cp members update own org" on public.tn_community_partners;
create policy "tn cp members update own org" on public.tn_community_partners
for update to authenticated using (public.tn_is_community_partner_member(id))
with check (public.tn_is_community_partner_member(id) and status in ('approved','featured'));

-- Partner managers may edit public-facing profile copy, never approval or identity controls.
create or replace function public.tn_cp_guard_partner_profile_update()
returns trigger language plpgsql security invoker set search_path = public
as $
begin
  if not public.tn_is_staff() and (
    new.id is distinct from old.id
    or new.slug is distinct from old.slug
    or new.organization_name is distinct from old.organization_name
    or new.category is distinct from old.category
    or new.status is distinct from old.status
    or new.is_published is distinct from old.is_published
    or new.featured_until is distinct from old.featured_until
    or new.approved_at is distinct from old.approved_at
    or new.approved_by is distinct from old.approved_by
    or new.created_at is distinct from old.created_at
  ) then
    raise exception 'Only Tacoma Nights staff may change partner approval, identity, or publication controls';
  end if;
  return new;
end;
$;
revoke all on function public.tn_cp_guard_partner_profile_update() from public, anon;
grant execute on function public.tn_cp_guard_partner_profile_update() to authenticated;
drop trigger if exists tn_cp_guard_partner_profile_update on public.tn_community_partners;
create trigger tn_cp_guard_partner_profile_update before update on public.tn_community_partners
for each row execute function public.tn_cp_guard_partner_profile_update();

drop policy if exists "tn cp application public submit" on public.tn_community_partner_applications;
create policy "tn cp application public submit" on public.tn_community_partner_applications
for insert to anon,authenticated with check (status = 'received' and reviewed_by is null and reviewed_at is null and partner_id is null);
drop policy if exists "tn cp application staff read" on public.tn_community_partner_applications;
create policy "tn cp application staff read" on public.tn_community_partner_applications
for select to authenticated using (public.tn_is_staff());
drop policy if exists "tn cp application staff update" on public.tn_community_partner_applications;
create policy "tn cp application staff update" on public.tn_community_partner_applications
for update to authenticated using (public.tn_is_staff()) with check (public.tn_is_staff());

drop policy if exists "tn cp member read own membership" on public.tn_community_partner_members;
create policy "tn cp member read own membership" on public.tn_community_partner_members
for select to authenticated using (user_id = (select auth.uid()) or public.tn_is_staff());
drop policy if exists "tn cp staff manage memberships" on public.tn_community_partner_members;
create policy "tn cp staff manage memberships" on public.tn_community_partner_members
for all to authenticated using (public.tn_is_staff()) with check (public.tn_is_staff());

drop policy if exists "tn cp story public published" on public.tn_community_partner_stories;
create policy "tn cp story public published" on public.tn_community_partner_stories
for select to anon,authenticated using (status = 'published' and exists (
  select 1 from public.tn_community_partners p where p.id = partner_id and p.status in ('approved','featured') and p.is_published
));
drop policy if exists "tn cp story member read" on public.tn_community_partner_stories;
create policy "tn cp story member read" on public.tn_community_partner_stories
for select to authenticated using (public.tn_is_community_partner_member(partner_id) or public.tn_is_staff());
drop policy if exists "tn cp story member submit" on public.tn_community_partner_stories;
create policy "tn cp story member submit" on public.tn_community_partner_stories
for insert to authenticated with check (public.tn_is_community_partner_member(partner_id) and submitted_by = (select auth.uid()) and status in ('draft','submitted'));
drop policy if exists "tn cp story member update draft" on public.tn_community_partner_stories;
create policy "tn cp story member update draft" on public.tn_community_partner_stories
for update to authenticated using (public.tn_is_community_partner_member(partner_id) and submitted_by = (select auth.uid()))
with check (public.tn_is_community_partner_member(partner_id) and submitted_by = (select auth.uid()) and status in ('draft','submitted'));
drop policy if exists "tn cp story staff manage" on public.tn_community_partner_stories;
create policy "tn cp story staff manage" on public.tn_community_partner_stories
for all to authenticated using (public.tn_is_staff()) with check (public.tn_is_staff());

drop policy if exists "tn cp event public published" on public.tn_community_partner_events;
create policy "tn cp event public published" on public.tn_community_partner_events
for select to anon,authenticated using (status = 'published' and exists (
  select 1 from public.tn_community_partners p where p.id = partner_id and p.status in ('approved','featured') and p.is_published
));
drop policy if exists "tn cp event member read" on public.tn_community_partner_events;
create policy "tn cp event member read" on public.tn_community_partner_events
for select to authenticated using (public.tn_is_community_partner_member(partner_id) or public.tn_is_staff());
drop policy if exists "tn cp event member submit" on public.tn_community_partner_events;
create policy "tn cp event member submit" on public.tn_community_partner_events
for insert to authenticated with check (public.tn_is_community_partner_member(partner_id) and submitted_by = (select auth.uid()) and status = 'submitted');
drop policy if exists "tn cp event staff manage" on public.tn_community_partner_events;
create policy "tn cp event staff manage" on public.tn_community_partner_events
for all to authenticated using (public.tn_is_staff()) with check (public.tn_is_staff());

drop policy if exists "tn cp interview member read" on public.tn_community_partner_interviews;
create policy "tn cp interview member read" on public.tn_community_partner_interviews
for select to authenticated using (public.tn_is_community_partner_member(partner_id) or public.tn_is_staff());
drop policy if exists "tn cp interview member request" on public.tn_community_partner_interviews;
create policy "tn cp interview member request" on public.tn_community_partner_interviews
for insert to authenticated with check (public.tn_is_community_partner_member(partner_id) and requested_by = (select auth.uid()) and status = 'requested');
drop policy if exists "tn cp interview staff manage" on public.tn_community_partner_interviews;
create policy "tn cp interview staff manage" on public.tn_community_partner_interviews
for all to authenticated using (public.tn_is_staff()) with check (public.tn_is_staff());

drop policy if exists "tn cp activity staff read" on public.tn_community_partner_activity;
create policy "tn cp activity staff read" on public.tn_community_partner_activity
for select to authenticated using (public.tn_is_staff());
drop policy if exists "tn cp activity staff insert" on public.tn_community_partner_activity;
create policy "tn cp activity staff insert" on public.tn_community_partner_activity
for insert to authenticated with check (public.tn_is_staff() and actor_id = (select auth.uid()));

-- Explicit grants: policies alone do not grant Data API access.
revoke all on public.tn_community_partners, public.tn_community_partner_applications,
 public.tn_community_partner_members, public.tn_community_partner_stories,
 public.tn_community_partner_events, public.tn_community_partner_interviews,
 public.tn_community_partner_activity from anon,authenticated;
grant select on public.tn_community_partners to anon,authenticated;
grant insert (organization_name,category,contact_name,contact_email,contact_phone,website_url,mission,community_served,partnership_goals,interests,status) on public.tn_community_partner_applications to anon,authenticated;
grant select,update on public.tn_community_partner_applications to authenticated;
grant select,insert,update,delete on public.tn_community_partner_members to authenticated;
grant insert,update on public.tn_community_partners to authenticated;
grant select,insert,update on public.tn_community_partner_stories to authenticated;
grant select,insert,update on public.tn_community_partner_events to authenticated;
grant select,insert,update on public.tn_community_partner_interviews to authenticated;
grant select,insert on public.tn_community_partner_activity to authenticated;

-- Private media bucket. Object key must begin with the partner UUID; no anonymous uploads or public reads.
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('tn-community-partners','tn-community-partners',false,52428800,
  array['image/jpeg','image/png','image/webp','application/pdf','video/mp4','video/webm'])
on conflict (id) do update set public=false,file_size_limit=52428800,allowed_mime_types=excluded.allowed_mime_types;
drop policy if exists "tn cp member upload own media" on storage.objects;
create policy "tn cp member upload own media" on storage.objects
for insert to authenticated with check (
  bucket_id='tn-community-partners'
  and (storage.foldername(name))[1] ~* '^[0-9a-f-]{36}$'
  and public.tn_is_community_partner_member(((storage.foldername(name))[1])::uuid)
);
drop policy if exists "tn cp member read own media" on storage.objects;
create policy "tn cp member read own media" on storage.objects
for select to authenticated using (
  bucket_id='tn-community-partners'
  and (
    public.tn_is_staff()
    or ((storage.foldername(name))[1] ~* '^[0-9a-f-]{36}$'
        and public.tn_is_community_partner_member(((storage.foldername(name))[1])::uuid))
  )
);
drop policy if exists "tn cp staff delete media" on storage.objects;
create policy "tn cp staff delete media" on storage.objects
for delete to authenticated using (bucket_id='tn-community-partners' and public.tn_is_staff());

comment on table public.tn_community_partners is 'Approved public directory records for Tacoma Nights Community Partners.';
comment on table public.tn_community_partner_applications is 'Private free-partnership applications; reviewed by Tacoma Nights staff.';
comment on table public.tn_community_partner_stories is 'Partner story submissions with editorial and production linkage.';
