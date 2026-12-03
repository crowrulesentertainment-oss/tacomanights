alter table public.tn_partner_editorial
  add column if not exists production_episode_id uuid references public.tn_production_episodes(id) on delete set null,
  add column if not exists broadcast_archive_id uuid references public.tn_broadcast_archive(id) on delete set null,
  add column if not exists archive_followup_status text not null default 'not_started' check (archive_followup_status in ('not_started','awaiting_archive','archived','followup_complete'));

create table if not exists public.tn_partner_episode_segments (
  id uuid primary key default gen_random_uuid(),
  editorial_id uuid not null references public.tn_partner_editorial(id) on delete cascade,
  organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
  production_episode_id uuid not null references public.tn_production_episodes(id) on delete cascade,
  segment_title text not null,
  sort_order integer not null default 0,
  duration_minutes integer not null default 5 check (duration_minutes between 1 and 120),
  host_or_lead text,
  producer_notes text,
  production_cue text,
  status text not null default 'planned' check (status in ('planned','confirmed','recorded','cut','aired','removed')),
  created_by uuid not null,
  updated_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(editorial_id,production_episode_id)
);
create index if not exists tn_partner_episode_segments_episode_idx on public.tn_partner_episode_segments(production_episode_id,sort_order);

create table if not exists public.tn_partner_media_packages (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
  editorial_id uuid not null references public.tn_partner_editorial(id) on delete cascade,
  production_episode_id uuid references public.tn_production_episodes(id) on delete set null,
  package_title text not null,
  package_summary text not null default '',
  asset_document_ids uuid[] not null default '{}',
  package_notes text,
  status text not null default 'draft' check (status in ('draft','assembling','ready_for_review','approved','delivered','changes_requested')),
  partner_visible boolean not null default false,
  created_by uuid not null,
  reviewed_by uuid,
  approved_at timestamptz,
  delivered_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists tn_partner_media_packages_org_idx on public.tn_partner_media_packages(organization_id,created_at desc);

create table if not exists public.tn_partner_pipeline_notifications (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
  editorial_id uuid references public.tn_partner_editorial(id) on delete cascade,
  recipient_user_id uuid not null,
  actor_id uuid,
  notification_type text not null,
  title text not null,
  message text not null,
  href text,
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists tn_partner_pipeline_notifications_recipient_idx on public.tn_partner_pipeline_notifications(recipient_user_id,created_at desc);

alter table public.tn_partner_episode_segments enable row level security;
alter table public.tn_partner_media_packages enable row level security;
alter table public.tn_partner_pipeline_notifications enable row level security;

drop policy if exists tn_partner_episode_segments_staff_all on public.tn_partner_episode_segments;
create policy tn_partner_episode_segments_staff_all on public.tn_partner_episode_segments for all to authenticated using (public.tn_is_staff()) with check (public.tn_is_staff());

drop policy if exists tn_partner_media_packages_staff_all on public.tn_partner_media_packages;
create policy tn_partner_media_packages_staff_all on public.tn_partner_media_packages for all to authenticated using (public.tn_is_staff()) with check (public.tn_is_staff());
drop policy if exists tn_partner_media_packages_partner_read on public.tn_partner_media_packages;
create policy tn_partner_media_packages_partner_read on public.tn_partner_media_packages for select to authenticated using (
 partner_visible=true and status='delivered' and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_media_packages.organization_id and m.user_id=(select auth.uid()) and m.status='active')
);

drop policy if exists tn_partner_pipeline_notifications_staff_insert on public.tn_partner_pipeline_notifications;
create policy tn_partner_pipeline_notifications_staff_insert on public.tn_partner_pipeline_notifications for insert to authenticated with check (public.tn_is_staff() and actor_id=(select auth.uid()));
drop policy if exists tn_partner_pipeline_notifications_recipient_read on public.tn_partner_pipeline_notifications;
create policy tn_partner_pipeline_notifications_recipient_read on public.tn_partner_pipeline_notifications for select to authenticated using (
 recipient_user_id=(select auth.uid()) and (
  public.tn_is_staff() or exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_pipeline_notifications.organization_id and m.user_id=(select auth.uid()) and m.status='active')
 )
);
drop policy if exists tn_partner_pipeline_notifications_recipient_update on public.tn_partner_pipeline_notifications;
create policy tn_partner_pipeline_notifications_recipient_update on public.tn_partner_pipeline_notifications for update to authenticated using (recipient_user_id=(select auth.uid())) with check (recipient_user_id=(select auth.uid()));

grant select,insert,update,delete on public.tn_partner_episode_segments to authenticated;
grant select,insert,update,delete on public.tn_partner_media_packages to authenticated;
grant select,insert,update on public.tn_partner_pipeline_notifications to authenticated;
