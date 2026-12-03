create table if not exists public.tn_partner_editorial (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 submission_id uuid references public.tn_submissions(id) on delete set null,
 editorial_type text not null check (editorial_type in ('story_pitch','interview_pitch','event_submission','volunteer_opportunity')),
 workflow_status text not null default 'submitted' check (workflow_status in ('submitted','triage','assigned','research','preproduction','scheduled','in_production','awaiting_consent','ready_to_publish','published','declined','on_hold')),
 assigned_to uuid references auth.users(id) on delete set null,
 assignment_notes text,
 episode_label text,
 segment_title text,
 planned_for timestamptz,
 published_content_id uuid references public.tn_content(id) on delete set null,
 partner_visible boolean not null default true,
 created_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index if not exists tn_partner_editorial_org_created_idx on public.tn_partner_editorial(organization_id,created_at desc);
create index if not exists tn_partner_editorial_status_idx on public.tn_partner_editorial(workflow_status,updated_at desc);
create index if not exists tn_partner_editorial_assigned_idx on public.tn_partner_editorial(assigned_to) where assigned_to is not null;
create table if not exists public.tn_partner_editorial_consents (
 id uuid primary key default gen_random_uuid(),
 editorial_id uuid not null references public.tn_partner_editorial(id) on delete cascade,
 consent_type text not null check (consent_type in ('appearance_release','photo_video_release','location_permission','minor_guardian_release','music_or_artwork_permission','other')),
 status text not null default 'pending' check (status in ('pending','requested','received','verified','not_required','changes_requested')),
 declaration_name text,
 declaration_text text,
 declared_at timestamptz,
 evidence_document_id uuid references public.tn_partner_documents(id) on delete set null,
 reviewed_by uuid references auth.users(id) on delete set null,
 reviewed_at timestamptz,
 staff_notes text,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique(editorial_id,consent_type)
);
create index if not exists tn_partner_editorial_consents_item_idx on public.tn_partner_editorial_consents(editorial_id);
alter table public.tn_partner_editorial enable row level security;
alter table public.tn_partner_editorial_consents enable row level security;
grant select,insert,update on public.tn_partner_editorial to authenticated;
grant select,insert,update on public.tn_partner_editorial_consents to authenticated;
drop policy if exists tn_partner_editorial_select on public.tn_partner_editorial;
create policy tn_partner_editorial_select on public.tn_partner_editorial for select to authenticated using (
 exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_editorial.organization_id and m.user_id=(select auth.uid()) and m.status='active')
 or exists(select 1 from public.tn_memberships s where s.user_id=(select auth.uid()) and s.status='active' and s.role in ('administrator','producer','editor','moderator'))
);
drop policy if exists tn_partner_editorial_partner_insert on public.tn_partner_editorial;
create policy tn_partner_editorial_partner_insert on public.tn_partner_editorial for insert to authenticated with check (
 created_by=(select auth.uid()) and workflow_status='submitted' and assigned_to is null and published_content_id is null
 and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_editorial.organization_id and m.user_id=(select auth.uid()) and m.status='active')
);
drop policy if exists tn_partner_editorial_staff_update on public.tn_partner_editorial;
create policy tn_partner_editorial_staff_update on public.tn_partner_editorial for update to authenticated using (
 exists(select 1 from public.tn_memberships s where s.user_id=(select auth.uid()) and s.status='active' and s.role in ('administrator','producer','editor','moderator'))
) with check (
 exists(select 1 from public.tn_memberships s where s.user_id=(select auth.uid()) and s.status='active' and s.role in ('administrator','producer','editor','moderator'))
);
drop policy if exists tn_partner_editorial_partner_read_consents on public.tn_partner_editorial_consents;
create policy tn_partner_editorial_partner_read_consents on public.tn_partner_editorial_consents for select to authenticated using (
 exists(select 1 from public.tn_partner_editorial e join public.tn_partner_members m on m.organization_id=e.organization_id where e.id=tn_partner_editorial_consents.editorial_id and m.user_id=(select auth.uid()) and m.status='active')
 or exists(select 1 from public.tn_memberships s where s.user_id=(select auth.uid()) and s.status='active' and s.role in ('administrator','producer','editor','moderator'))
);
drop policy if exists tn_partner_editorial_partner_insert_consents on public.tn_partner_editorial_consents;
create policy tn_partner_editorial_partner_insert_consents on public.tn_partner_editorial_consents for insert to authenticated with check (
 status='pending' and reviewed_by is null and reviewed_at is null
 and exists(select 1 from public.tn_partner_editorial e join public.tn_partner_members m on m.organization_id=e.organization_id where e.id=tn_partner_editorial_consents.editorial_id and m.user_id=(select auth.uid()) and m.status='active')
);
drop policy if exists tn_partner_editorial_staff_update_consents on public.tn_partner_editorial_consents;
create policy tn_partner_editorial_staff_update_consents on public.tn_partner_editorial_consents for update to authenticated using (
 exists(select 1 from public.tn_memberships s where s.user_id=(select auth.uid()) and s.status='active' and s.role in ('administrator','producer','editor','moderator'))
) with check (
 exists(select 1 from public.tn_memberships s where s.user_id=(select auth.uid()) and s.status='active' and s.role in ('administrator','producer','editor','moderator'))
);
