-- Tacoma Nights Community Partners Phase 2
-- Organization directory, staff approval, verification audit, and partner membership foundation.
-- Additive only: reuses tn_submissions and the existing tn_is_staff() authorization function.

create table if not exists public.tn_partner_organizations (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name text not null,
  category text not null default 'Community organization',
  short_description text not null default '',
  mission text not null default '',
  description text not null default '',
  service_areas text[] not null default '{}',
  website text,
  public_contact text,
  status text not null default 'pending'
    check (status in ('pending','approved','suspended','archived')),
  verification_status text not null default 'unverified'
    check (verification_status in ('unverified','pending','verified','needs_review')),
  is_published boolean not null default false,
  source_submission_id uuid references public.tn_submissions(id) on delete set null,
  approved_by uuid references auth.users(id) on delete set null,
  approved_at timestamptz,
  verified_by uuid references auth.users(id) on delete set null,
  verified_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint tn_partner_publish_requires_approval_and_verification
    check (not is_published or (status = 'approved' and verification_status = 'verified'))
);

create unique index if not exists tn_partner_source_submission_uidx
  on public.tn_partner_organizations(source_submission_id)
  where source_submission_id is not null;
create index if not exists tn_partner_public_directory_idx
  on public.tn_partner_organizations(status, is_published, name);
create index if not exists tn_partner_verification_idx
  on public.tn_partner_organizations(verification_status, updated_at desc);

create table if not exists public.tn_partner_members (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  member_role text not null default 'member'
    check (member_role in ('primary_contact','administrator','member')),
  status text not null default 'invited'
    check (status in ('invited','active','suspended')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (organization_id, user_id)
);
create index if not exists tn_partner_members_user_idx
  on public.tn_partner_members(user_id, status);

create table if not exists public.tn_partner_verification_events (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
  actor_id uuid references auth.users(id) on delete set null,
  event_type text not null
    check (event_type in ('verified','verification_revoked','needs_review','published','unpublished','suspended','reinstated')),
  notes text not null default '',
  created_at timestamptz not null default now()
);
create index if not exists tn_partner_verification_events_org_idx
  on public.tn_partner_verification_events(organization_id, created_at desc);

alter table public.tn_partner_organizations enable row level security;
alter table public.tn_partner_members enable row level security;
alter table public.tn_partner_verification_events enable row level security;

drop policy if exists "tn partners public published read" on public.tn_partner_organizations;
create policy "tn partners public published read"
  on public.tn_partner_organizations for select to anon, authenticated
  using (status = 'approved' and verification_status = 'verified' and is_published = true);

drop policy if exists "tn partners staff manage" on public.tn_partner_organizations;
create policy "tn partners staff manage"
  on public.tn_partner_organizations for all to authenticated
  using (public.tn_is_staff())
  with check (public.tn_is_staff());

drop policy if exists "tn partner members read own" on public.tn_partner_members;
create policy "tn partner members read own"
  on public.tn_partner_members for select to authenticated
  using (user_id = (select auth.uid()) or public.tn_is_staff());

drop policy if exists "tn partner members staff manage" on public.tn_partner_members;
create policy "tn partner members staff manage"
  on public.tn_partner_members for all to authenticated
  using (public.tn_is_staff())
  with check (public.tn_is_staff());

drop policy if exists "tn partner verification staff read" on public.tn_partner_verification_events;
create policy "tn partner verification staff read"
  on public.tn_partner_verification_events for select to authenticated
  using (public.tn_is_staff());

drop policy if exists "tn partner verification staff insert" on public.tn_partner_verification_events;
create policy "tn partner verification staff insert"
  on public.tn_partner_verification_events for insert to authenticated
  with check (public.tn_is_staff() and actor_id = (select auth.uid()));

grant select on public.tn_partner_organizations to anon, authenticated;
grant insert, update, delete on public.tn_partner_organizations to authenticated;
grant select on public.tn_partner_members to authenticated;
grant insert, update, delete on public.tn_partner_members to authenticated;
grant select, insert on public.tn_partner_verification_events to authenticated;

comment on table public.tn_partner_organizations is
  'Approved Tacoma Nights Community Partners. Public reads require approved, verified, and published state.';
comment on table public.tn_partner_members is
  'Future partner portal membership assignments; staff-managed in Phase 2.';
comment on table public.tn_partner_verification_events is
  'Staff-only audit trail for organization verification and publication actions.';
