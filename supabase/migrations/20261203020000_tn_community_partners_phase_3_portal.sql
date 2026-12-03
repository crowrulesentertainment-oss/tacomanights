-- Tacoma Nights Community Partners Phase 3
-- Partner portal, organization-scoped messaging, private documents, and relationship activity.
-- Uses Phase 2 tn_partner_organizations / tn_partner_members and existing private Storage bucket.

alter table public.tn_partner_members
  add column if not exists invited_by uuid references auth.users(id) on delete set null;

create table if not exists public.tn_partner_messages (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete restrict,
  message text not null check (char_length(trim(message)) between 1 and 10000),
  created_at timestamptz not null default now()
);
create index if not exists tn_partner_messages_org_created_idx
  on public.tn_partner_messages(organization_id, created_at desc);

create table if not exists public.tn_partner_documents (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
  uploaded_by uuid not null references auth.users(id) on delete restrict,
  file_name text not null,
  storage_path text not null unique,
  mime_type text not null,
  file_size bigint not null check (file_size > 0 and file_size <= 52428800),
  document_type text not null default 'general'
    check (document_type in ('general','logo','photo','video','press_kit','event_material','other')),
  status text not null default 'submitted'
    check (status in ('submitted','reviewing','approved','needs_changes','archived')),
  staff_notes text,
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists tn_partner_documents_org_created_idx
  on public.tn_partner_documents(organization_id, created_at desc);

create table if not exists public.tn_partner_activity (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
  actor_id uuid references auth.users(id) on delete set null,
  activity_type text not null
    check (activity_type in ('profile_updated','message_sent','document_uploaded','document_reviewed','member_invited','member_status_changed','staff_note')),
  summary text not null,
  details jsonb not null default '{}'::jsonb,
  visible_to_partner boolean not null default true,
  created_at timestamptz not null default now()
);
create index if not exists tn_partner_activity_org_created_idx
  on public.tn_partner_activity(organization_id, created_at desc);

alter table public.tn_partner_messages enable row level security;
alter table public.tn_partner_documents enable row level security;
alter table public.tn_partner_activity enable row level security;

-- Partner members can read their approved organization's profile.
drop policy if exists "tn partner org member read own" on public.tn_partner_organizations;
create policy "tn partner org member read own"
  on public.tn_partner_organizations for select to authenticated
  using (
    public.tn_is_staff()
    or (
      status = 'approved'
      and exists (
        select 1 from public.tn_partner_members m
        where m.organization_id = id
          and m.user_id = (select auth.uid())
          and m.status = 'active'
      )
    )
  );

-- Partner members may edit profile content, but a trigger protects approval,
-- verification, publication, and audit fields from partner-side modification.
drop policy if exists "tn partner org member update profile" on public.tn_partner_organizations;
create policy "tn partner org member update profile"
  on public.tn_partner_organizations for update to authenticated
  using (
    exists (
      select 1 from public.tn_partner_members m
      where m.organization_id = id
        and m.user_id = (select auth.uid())
        and m.status = 'active'
        and m.member_role in ('primary_contact','administrator')
    )
  )
  with check (
    exists (
      select 1 from public.tn_partner_members m
      where m.organization_id = id
        and m.user_id = (select auth.uid())
        and m.status = 'active'
        and m.member_role in ('primary_contact','administrator')
    )
  );

create or replace function public.tn_partner_guard_profile_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if not public.tn_is_staff() then
    if new.id is distinct from old.id
      or new.slug is distinct from old.slug
      or new.status is distinct from old.status
      or new.verification_status is distinct from old.verification_status
      or new.is_published is distinct from old.is_published
      or new.source_submission_id is distinct from old.source_submission_id
      or new.approved_by is distinct from old.approved_by
      or new.approved_at is distinct from old.approved_at
      or new.verified_by is distinct from old.verified_by
      or new.verified_at is distinct from old.verified_at
      or new.created_at is distinct from old.created_at then
      raise exception 'Partner members may only edit public organization profile fields';
    end if;
    new.updated_at := now();
  end if;
  return new;
end;
$$;

drop trigger if exists tn_partner_guard_profile_update on public.tn_partner_organizations;
create trigger tn_partner_guard_profile_update
before update on public.tn_partner_organizations
for each row execute function public.tn_partner_guard_profile_update();

-- Messages are visible only to active members of the same organization and staff.
drop policy if exists "tn partner messages read org" on public.tn_partner_messages;
create policy "tn partner messages read org"
  on public.tn_partner_messages for select to authenticated
  using (
    public.tn_is_staff()
    or exists (
      select 1 from public.tn_partner_members m
      where m.organization_id = tn_partner_messages.organization_id
        and m.user_id = (select auth.uid())
        and m.status = 'active'
    )
  );
drop policy if exists "tn partner messages send org" on public.tn_partner_messages;
create policy "tn partner messages send org"
  on public.tn_partner_messages for insert to authenticated
  with check (
    sender_id = (select auth.uid())
    and (
      public.tn_is_staff()
      or exists (
        select 1 from public.tn_partner_members m
        where m.organization_id = tn_partner_messages.organization_id
          and m.user_id = (select auth.uid())
          and m.status = 'active'
      )
    )
  );

-- Document metadata follows the same organization boundary; only staff can review it.
drop policy if exists "tn partner documents read org" on public.tn_partner_documents;
create policy "tn partner documents read org"
  on public.tn_partner_documents for select to authenticated
  using (
    public.tn_is_staff()
    or exists (
      select 1 from public.tn_partner_members m
      where m.organization_id = tn_partner_documents.organization_id
        and m.user_id = (select auth.uid())
        and m.status = 'active'
    )
  );
drop policy if exists "tn partner documents submit org" on public.tn_partner_documents;
create policy "tn partner documents submit org"
  on public.tn_partner_documents for insert to authenticated
  with check (
    uploaded_by = (select auth.uid())
    and status = 'submitted'
    and reviewed_by is null
    and reviewed_at is null
    and exists (
      select 1 from public.tn_partner_members m
      where m.organization_id = tn_partner_documents.organization_id
        and m.user_id = (select auth.uid())
        and m.status = 'active'
    )
  );
drop policy if exists "tn partner documents staff manage" on public.tn_partner_documents;
create policy "tn partner documents staff manage"
  on public.tn_partner_documents for update to authenticated
  using (public.tn_is_staff())
  with check (public.tn_is_staff());

-- Partner-visible activity can be read by members; staff can read the full audit.
drop policy if exists "tn partner activity read org" on public.tn_partner_activity;
create policy "tn partner activity read org"
  on public.tn_partner_activity for select to authenticated
  using (
    public.tn_is_staff()
    or (
      visible_to_partner = true
      and exists (
        select 1 from public.tn_partner_members m
        where m.organization_id = tn_partner_activity.organization_id
          and m.user_id = (select auth.uid())
          and m.status = 'active'
      )
    )
  );
drop policy if exists "tn partner activity insert org" on public.tn_partner_activity;
create policy "tn partner activity insert org"
  on public.tn_partner_activity for insert to authenticated
  with check (
    actor_id = (select auth.uid())
    and (
      public.tn_is_staff()
      or (
        visible_to_partner = true
        and activity_type in ('profile_updated','message_sent','document_uploaded')
        and exists (
          select 1 from public.tn_partner_members m
          where m.organization_id = tn_partner_activity.organization_id
            and m.user_id = (select auth.uid())
            and m.status = 'active'
        )
      )
    )
  );

grant select on public.tn_partner_messages to authenticated;
grant insert on public.tn_partner_messages to authenticated;
grant select on public.tn_partner_documents to authenticated;
grant insert on public.tn_partner_documents to authenticated;
grant update on public.tn_partner_documents to authenticated;
grant select, insert on public.tn_partner_activity to authenticated;

-- Reuse the existing private tn-community-partners bucket. Object paths begin with
-- the organization UUID. Never make this bucket public.
drop policy if exists "tn cp member read own media" on storage.objects;
drop policy if exists "tn cp member upload own media" on storage.objects;
drop policy if exists "tn cp staff delete media" on storage.objects;

create policy "tn partner private media read"
on storage.objects for select to authenticated
using (
  bucket_id = 'tn-community-partners'
  and (
    public.tn_is_staff()
    or (
      (storage.foldername(name))[1] ~* '^[0-9a-f-]{36}$'
      and exists (
        select 1 from public.tn_partner_members m
        where m.organization_id = ((storage.foldername(name))[1])::uuid
          and m.user_id = (select auth.uid())
          and m.status = 'active'
      )
    )
  )
);

create policy "tn partner private media upload"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'tn-community-partners'
  and (storage.foldername(name))[1] ~* '^[0-9a-f-]{36}$'
  and (
    public.tn_is_staff()
    or exists (
      select 1 from public.tn_partner_members m
      where m.organization_id = ((storage.foldername(name))[1])::uuid
        and m.user_id = (select auth.uid())
        and m.status = 'active'
    )
  )
);

create policy "tn partner private media staff delete"
on storage.objects for delete to authenticated
using (
  bucket_id = 'tn-community-partners'
  and public.tn_is_staff()
);

grant select, insert, update, delete on public.tn_partner_messages to authenticated;
grant select, insert, update, delete on public.tn_partner_documents to authenticated;
grant select, insert on public.tn_partner_activity to authenticated;
