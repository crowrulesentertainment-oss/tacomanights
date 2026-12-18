-- Community 43.0: Resource Exchange & Partner Capacity Network
create table public.tn_gov_resource_offers_43 (
 id uuid primary key default gen_random_uuid(),
 partner_id uuid not null references public.tn_partner_organizations(id) on delete restrict,
 submitted_by uuid not null references auth.users(id) on delete cascade,
 title text not null check (length(trim(title)) between 3 and 140),
 resource_type text not null check (resource_type in ('equipment','venue','professional_service','materials','transportation','volunteer_capacity','funding_in_kind','other')),
 description text not null check (length(trim(description)) between 10 and 1600),
 quantity integer not null check (quantity > 0),
 unit_label text not null check (length(trim(unit_label)) between 1 and 40),
 area_name text not null check (length(trim(area_name)) between 2 and 100),
 availability_window text,
 status text not null default 'pending' check (status in ('pending','published','matched','partially_fulfilled','fulfilled','closed','rejected')),
 reviewed_by uuid references auth.users(id) on delete set null,
 reviewed_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table public.tn_gov_resource_requests_43 (
 id uuid primary key default gen_random_uuid(),
 submitted_by uuid not null references auth.users(id) on delete cascade,
 project_title text not null check (length(trim(project_title)) between 3 and 140),
 resource_type text not null check (resource_type in ('equipment','venue','professional_service','materials','transportation','volunteer_capacity','funding_in_kind','other')),
 description text not null check (length(trim(description)) between 10 and 1600),
 quantity integer not null check (quantity > 0),
 unit_label text not null check (length(trim(unit_label)) between 1 and 40),
 area_name text not null check (length(trim(area_name)) between 2 and 100),
 needed_by date,
 status text not null default 'pending' check (status in ('pending','reviewing','matched','partially_fulfilled','fulfilled','closed','rejected')),
 reviewed_by uuid references auth.users(id) on delete set null,
 reviewed_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table public.tn_gov_resource_matches_43 (
 id uuid primary key default gen_random_uuid(),
 offer_id uuid not null references public.tn_gov_resource_offers_43(id) on delete restrict,
 request_id uuid not null references public.tn_gov_resource_requests_43(id) on delete restrict,
 coordination_note text,
 status text not null default 'proposed' check (status in ('proposed','accepted','declined','in_progress','fulfilled','cancelled')),
 created_by uuid not null references auth.users(id) on delete restrict,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique(offer_id,request_id)
);
create index tn_gov_resource_offers_43_public_idx on public.tn_gov_resource_offers_43(status,resource_type,area_name);
create index tn_gov_resource_offers_43_partner_idx on public.tn_gov_resource_offers_43(partner_id);
create index tn_gov_resource_requests_43_owner_idx on public.tn_gov_resource_requests_43(submitted_by,status);
create index tn_gov_resource_matches_43_offer_idx on public.tn_gov_resource_matches_43(offer_id);
create index tn_gov_resource_matches_43_request_idx on public.tn_gov_resource_matches_43(request_id);
alter table public.tn_gov_resource_offers_43 enable row level security;
alter table public.tn_gov_resource_requests_43 enable row level security;
alter table public.tn_gov_resource_matches_43 enable row level security;
grant select on public.tn_gov_resource_offers_43 to anon, authenticated;
grant insert,update,delete on public.tn_gov_resource_offers_43 to authenticated;
grant select,insert,update,delete on public.tn_gov_resource_requests_43 to authenticated;
grant select,insert,update,delete on public.tn_gov_resource_matches_43 to authenticated;
create policy "Published resource offers are public" on public.tn_gov_resource_offers_43 for select to anon,authenticated using (status='published' or submitted_by=(select auth.uid()) or (select public.crowrules_is_admin()));
create policy "Signed-in members submit own resource offers" on public.tn_gov_resource_offers_43 for insert to authenticated with check (submitted_by=(select auth.uid()) and status='pending');
create policy "Admins manage resource offers" on public.tn_gov_resource_offers_43 for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()));
create policy "Members see own requests and admins see all" on public.tn_gov_resource_requests_43 for select to authenticated using (submitted_by=(select auth.uid()) or (select public.crowrules_is_admin()));
create policy "Members submit own private requests" on public.tn_gov_resource_requests_43 for insert to authenticated with check (submitted_by=(select auth.uid()) and status='pending');
create policy "Admins manage private requests" on public.tn_gov_resource_requests_43 for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()));
create policy "Admins manage resource matches" on public.tn_gov_resource_matches_43 for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()));
