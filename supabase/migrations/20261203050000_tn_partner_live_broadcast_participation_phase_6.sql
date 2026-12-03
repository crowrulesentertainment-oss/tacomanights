-- Tacoma Nights Community Partners Phase 6: live broadcast participation
create table if not exists public.tn_partner_broadcast_requests (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 editorial_id uuid references public.tn_partner_editorial(id) on delete set null, production_episode_id uuid references public.tn_production_episodes(id) on delete set null,
 request_type text not null check (request_type in ('interview','remote_guest','event_announcement','volunteer_spotlight')),
 title text not null check (char_length(trim(title)) between 3 and 180), details text not null check (char_length(trim(details)) between 10 and 6000),
 participant_name text not null check (char_length(trim(participant_name)) between 2 and 160), participant_email text, participant_phone text,
 preferred_dates jsonb not null default '[]'::jsonb, location text, remote_participation boolean not null default false, accessibility_notes text,
 status text not null default 'submitted' check (status in ('submitted','triage','approved','scheduled','declined','cancelled','completed')),
 scheduled_start_at timestamptz, scheduled_end_at timestamptz, producer_notes text,
 requested_by uuid not null references auth.users(id) on delete restrict, reviewed_by uuid references auth.users(id) on delete set null, reviewed_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 check (scheduled_end_at is null or scheduled_start_at is null or scheduled_end_at > scheduled_start_at)
);
create index if not exists tn_partner_broadcast_requests_org_schedule_idx on public.tn_partner_broadcast_requests(organization_id,scheduled_start_at);
create index if not exists tn_partner_broadcast_requests_status_idx on public.tn_partner_broadcast_requests(status,created_at desc);
create table if not exists public.tn_partner_broadcast_graphics (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 broadcast_request_id uuid references public.tn_partner_broadcast_requests(id) on delete set null, editorial_id uuid references public.tn_partner_editorial(id) on delete set null,
 production_episode_id uuid references public.tn_production_episodes(id) on delete set null,
 graphic_type text not null default 'lower_third' check (graphic_type in ('lower_third','event_card','volunteer_callout','media_feature')),
 organization_name text not null, display_title text not null check (char_length(trim(display_title)) between 1 and 180), display_subtitle text not null default '',
 media_document_id uuid references public.tn_partner_documents(id) on delete set null, media_url text,
 status text not null default 'draft' check (status in ('draft','approved','queued','on_air','aired','withdrawn')),
 sort_order integer not null default 0, starts_at timestamptz, ends_at timestamptz,
 created_by uuid not null references auth.users(id) on delete restrict, updated_by uuid references auth.users(id) on delete set null,
 on_air_by uuid references auth.users(id) on delete set null, on_air_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(), check (media_url is null or media_url ~ '^https://')
);
create index if not exists tn_partner_broadcast_graphics_status_idx on public.tn_partner_broadcast_graphics(status,sort_order,updated_at desc);
create table if not exists public.tn_partner_broadcast_followups (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 broadcast_request_id uuid references public.tn_partner_broadcast_requests(id) on delete set null, editorial_id uuid references public.tn_partner_editorial(id) on delete set null,
 broadcast_archive_id uuid references public.tn_broadcast_archive(id) on delete set null, clip_title text not null, clip_url text,
 published_content_id uuid references public.tn_content(id) on delete set null, summary text not null default '',
 status text not null default 'draft' check (status in ('draft','ready','delivered')), partner_visible boolean not null default false,
 created_by uuid not null references auth.users(id) on delete restrict, delivered_at timestamptz, created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 check (clip_url is null or clip_url ~ '^https://')
);
create index if not exists tn_partner_broadcast_followups_org_idx on public.tn_partner_broadcast_followups(organization_id,created_at desc);
alter table public.tn_partner_broadcast_requests enable row level security;
alter table public.tn_partner_broadcast_graphics enable row level security;
alter table public.tn_partner_broadcast_followups enable row level security;
drop policy if exists tn_partner_broadcast_requests_partner_read on public.tn_partner_broadcast_requests;
create policy tn_partner_broadcast_requests_partner_read on public.tn_partner_broadcast_requests for select to authenticated using (public.tn_is_staff() or exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_broadcast_requests.organization_id and m.user_id=(select auth.uid()) and m.status='active'));
drop policy if exists tn_partner_broadcast_requests_partner_insert on public.tn_partner_broadcast_requests;
create policy tn_partner_broadcast_requests_partner_insert on public.tn_partner_broadcast_requests for insert to authenticated with check (requested_by=(select auth.uid()) and status='submitted' and reviewed_by is null and reviewed_at is null and exists(select 1 from public.tn_partner_members m join public.tn_partner_organizations o on o.id=m.organization_id where m.organization_id=tn_partner_broadcast_requests.organization_id and m.user_id=(select auth.uid()) and m.status='active' and o.status='approved'));
drop policy if exists tn_partner_broadcast_requests_staff_manage on public.tn_partner_broadcast_requests;
create policy tn_partner_broadcast_requests_staff_manage on public.tn_partner_broadcast_requests for all to authenticated using (public.tn_is_staff()) with check (public.tn_is_staff());
drop policy if exists tn_partner_broadcast_graphics_staff_manage on public.tn_partner_broadcast_graphics;
create policy tn_partner_broadcast_graphics_staff_manage on public.tn_partner_broadcast_graphics for all to authenticated using (public.tn_is_staff()) with check (public.tn_is_staff());
drop policy if exists tn_partner_broadcast_graphics_public_on_air on public.tn_partner_broadcast_graphics;
create policy tn_partner_broadcast_graphics_public_on_air on public.tn_partner_broadcast_graphics for select to anon,authenticated using (status='on_air');
drop policy if exists tn_partner_broadcast_followups_staff_manage on public.tn_partner_broadcast_followups;
create policy tn_partner_broadcast_followups_staff_manage on public.tn_partner_broadcast_followups for all to authenticated using (public.tn_is_staff()) with check (public.tn_is_staff());
drop policy if exists tn_partner_broadcast_followups_partner_read on public.tn_partner_broadcast_followups;
create policy tn_partner_broadcast_followups_partner_read on public.tn_partner_broadcast_followups for select to authenticated using (status='delivered' and partner_visible=true and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_broadcast_followups.organization_id and m.user_id=(select auth.uid()) and m.status='active'));
grant select,insert,update,delete on public.tn_partner_broadcast_requests to authenticated;
grant select,insert,update,delete on public.tn_partner_broadcast_graphics to authenticated;
grant select on public.tn_partner_broadcast_graphics to anon;
grant select,insert,update,delete on public.tn_partner_broadcast_followups to authenticated;
do $$ begin if exists(select 1 from pg_publication where pubname='supabase_realtime') and not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='tn_partner_broadcast_graphics') then alter publication supabase_realtime add table public.tn_partner_broadcast_graphics; end if; end $$;
