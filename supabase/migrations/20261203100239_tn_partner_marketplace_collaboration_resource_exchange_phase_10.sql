create table if not exists public.tn_partner_collaboration_requests (
 id uuid primary key default gen_random_uuid(),
 from_organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 to_organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 created_by uuid not null references auth.users(id) on delete restrict,
 title text not null check (char_length(btrim(title)) between 5 and 180),
 collaboration_type text not null default 'joint_event' check (collaboration_type in ('joint_event','cross_promotion','volunteer_exchange','resource_sharing','joint_campaign','community_initiative','other')),
 proposal text not null check (char_length(btrim(proposal)) between 20 and 5000),
 desired_outcome text check (desired_outcome is null or char_length(desired_outcome)<=1500),
 preferred_timing text check (preferred_timing is null or char_length(preferred_timing)<=300),
 status text not null default 'pending' check (status in ('pending','accepted','declined','withdrawn','completed')),
 response_note text check (response_note is null or char_length(response_note)<=1500),
 responded_by uuid references auth.users(id) on delete set null,
 responded_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint tn_partner_collaboration_distinct_orgs check (from_organization_id <> to_organization_id)
);
create index if not exists tn_partner_collab_from_status_idx on public.tn_partner_collaboration_requests(from_organization_id,status,created_at desc);
create index if not exists tn_partner_collab_to_status_idx on public.tn_partner_collaboration_requests(to_organization_id,status,created_at desc);
create table if not exists public.tn_partner_resource_listings (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 created_by uuid not null references auth.users(id) on delete restrict,
 listing_type text not null check (listing_type in ('offer','request')),
 resource_category text not null check (resource_category in ('venue_space','equipment','volunteers','professional_skills','promotion','event_support','transportation','materials','training','other')),
 title text not null check (char_length(btrim(title)) between 5 and 180),
 description text not null check (char_length(btrim(description)) between 20 and 5000),
 service_area text check (service_area is null or char_length(service_area)<=180),
 availability text check (availability is null or char_length(availability)<=500),
 contact_preference text not null default 'collaboration_request' check (contact_preference in ('collaboration_request','organization_website')),
 website_url text check (website_url is null or website_url ~* '^https://'),
 status text not null default 'pending_review' check (status in ('draft','pending_review','published','declined','closed')),
 staff_note text check (staff_note is null or char_length(staff_note)<=1500),
 reviewed_by uuid references auth.users(id) on delete set null,
 reviewed_at timestamptz,
 published_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index if not exists tn_partner_resource_public_idx on public.tn_partner_resource_listings(status,resource_category,created_at desc);
create index if not exists tn_partner_resource_org_idx on public.tn_partner_resource_listings(organization_id,status,created_at desc);
alter table public.tn_partner_collaboration_requests enable row level security;
alter table public.tn_partner_resource_listings enable row level security;
grant select, insert, update on public.tn_partner_collaboration_requests to authenticated;
grant select, insert, update on public.tn_partner_resource_listings to authenticated;
grant select on public.tn_partner_resource_listings to anon;
drop policy if exists tn_partner_collab_participant_read on public.tn_partner_collaboration_requests;
create policy tn_partner_collab_participant_read on public.tn_partner_collaboration_requests for select to authenticated using (
 public.tn_is_staff()
 or exists (select 1 from public.tn_partner_members m where m.organization_id=tn_partner_collaboration_requests.from_organization_id and m.user_id=(select auth.uid()) and m.status='active')
 or exists (select 1 from public.tn_partner_members m where m.organization_id=tn_partner_collaboration_requests.to_organization_id and m.user_id=(select auth.uid()) and m.status='active')
);
drop policy if exists tn_partner_collab_sender_insert on public.tn_partner_collaboration_requests;
create policy tn_partner_collab_sender_insert on public.tn_partner_collaboration_requests for insert to authenticated with check (
 created_by=(select auth.uid()) and status='pending' and responded_by is null and responded_at is null
 and exists (select 1 from public.tn_partner_organizations o where o.id=to_organization_id and o.status='approved' and o.is_published=true)
 and exists (select 1 from public.tn_partner_members m where m.organization_id=from_organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator'))
);
drop policy if exists tn_partner_collab_update_participant on public.tn_partner_collaboration_requests;
create policy tn_partner_collab_update_participant on public.tn_partner_collaboration_requests for update to authenticated using (
 public.tn_is_staff()
 or (status='pending' and exists (select 1 from public.tn_partner_members m where m.organization_id=tn_partner_collaboration_requests.to_organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')))
 or (status='pending' and created_by=(select auth.uid()))
) with check (
 public.tn_is_staff()
 or (status in ('accepted','declined') and responded_by=(select auth.uid()) and responded_at is not null and exists (select 1 from public.tn_partner_members m where m.organization_id=tn_partner_collaboration_requests.to_organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')))
 or (status='withdrawn' and created_by=(select auth.uid()) and responded_by is null and responded_at is null)
);
drop policy if exists tn_partner_resource_public_read on public.tn_partner_resource_listings;
create policy tn_partner_resource_public_read on public.tn_partner_resource_listings for select to anon,authenticated using (
 status='published' and exists (select 1 from public.tn_partner_organizations o where o.id=tn_partner_resource_listings.organization_id and o.status='approved' and o.is_published=true)
);
drop policy if exists tn_partner_resource_owner_read on public.tn_partner_resource_listings;
create policy tn_partner_resource_owner_read on public.tn_partner_resource_listings for select to authenticated using (
 public.tn_is_staff() or exists (select 1 from public.tn_partner_members m where m.organization_id=tn_partner_resource_listings.organization_id and m.user_id=(select auth.uid()) and m.status='active')
);
drop policy if exists tn_partner_resource_owner_insert on public.tn_partner_resource_listings;
create policy tn_partner_resource_owner_insert on public.tn_partner_resource_listings for insert to authenticated with check (
 created_by=(select auth.uid()) and status in ('draft','pending_review') and reviewed_by is null and reviewed_at is null and published_at is null
 and exists (select 1 from public.tn_partner_members m where m.organization_id=tn_partner_resource_listings.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator'))
);
drop policy if exists tn_partner_resource_owner_update on public.tn_partner_resource_listings;
create policy tn_partner_resource_owner_update on public.tn_partner_resource_listings for update to authenticated using (
 public.tn_is_staff() or exists (select 1 from public.tn_partner_members m where m.organization_id=tn_partner_resource_listings.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator'))
) with check (
 public.tn_is_staff() or (created_by=(select auth.uid()) and status in ('draft','pending_review','closed') and reviewed_by is null and reviewed_at is null and published_at is null
 and exists (select 1 from public.tn_partner_members m where m.organization_id=tn_partner_resource_listings.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')))
);
