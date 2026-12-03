create table if not exists public.tn_partner_funding_opportunities (
 id uuid primary key default gen_random_uuid(),
 funder_name text not null check(char_length(btrim(funder_name)) between 2 and 180),
 title text not null check(char_length(btrim(title)) between 5 and 180),
 description text not null check(char_length(btrim(description)) between 30 and 6000),
 eligibility text not null default '' check(char_length(eligibility)<=4000),
 funding_categories text[] not null default '{}',
 service_regions text[] not null default array['Tacoma & Pierce County']::text[],
 amount_min numeric(14,2) check(amount_min is null or amount_min>=0),
 amount_max numeric(14,2) check(amount_max is null or amount_max>=0),
 deadline date,
 application_url text check(application_url is null or application_url ~* '^https://'),
 source_url text check(source_url is null or source_url ~* '^https://'),
 status text not null default 'draft' check(status in ('draft','published','closed','archived')),
 created_by uuid not null references auth.users(id),
 reviewed_by uuid references auth.users(id),
 reviewed_at timestamptz,
 published_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint tn_partner_funding_amount_range check(amount_min is null or amount_max is null or amount_max>=amount_min)
);
create index if not exists tn_partner_funding_public_deadline_idx on public.tn_partner_funding_opportunities(status,deadline);
alter table public.tn_partner_funding_opportunities enable row level security;
create policy tn_partner_funding_public_read on public.tn_partner_funding_opportunities for select to anon,authenticated using(status='published' and (deadline is null or deadline>=current_date));
create policy tn_partner_funding_staff_manage on public.tn_partner_funding_opportunities for all to authenticated using(tn_is_staff()) with check(tn_is_staff());
grant select on public.tn_partner_funding_opportunities to anon,authenticated;
grant insert,update,delete on public.tn_partner_funding_opportunities to authenticated;

create table if not exists public.tn_partner_funding_interests (
 id uuid primary key default gen_random_uuid(),
 opportunity_id uuid not null references public.tn_partner_funding_opportunities(id) on delete cascade,
 organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 submitted_by uuid not null references auth.users(id),
 requested_amount numeric(14,2) check(requested_amount is null or requested_amount>=0),
 message text not null check(char_length(btrim(message)) between 20 and 4000),
 status text not null default 'submitted' check(status in ('submitted','under_review','referred','not_a_fit','withdrawn')),
 staff_note text check(staff_note is null or char_length(staff_note)<=2000),
 reviewed_by uuid references auth.users(id),
 reviewed_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique(opportunity_id,organization_id)
);
create index if not exists tn_partner_funding_interests_org_idx on public.tn_partner_funding_interests(organization_id,created_at desc);
create index if not exists tn_partner_funding_interests_status_idx on public.tn_partner_funding_interests(status,created_at);
alter table public.tn_partner_funding_interests enable row level security;
create policy tn_partner_funding_interest_org_read on public.tn_partner_funding_interests for select to authenticated using(tn_is_staff() or exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_funding_interests.organization_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_funding_interest_org_insert on public.tn_partner_funding_interests for insert to authenticated with check(submitted_by=(select auth.uid()) and status='submitted' and reviewed_by is null and reviewed_at is null and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_funding_interests.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')) and exists(select 1 from public.tn_partner_funding_opportunities f where f.id=tn_partner_funding_interests.opportunity_id and f.status='published' and (f.deadline is null or f.deadline>=current_date)));
create policy tn_partner_funding_interest_staff_update on public.tn_partner_funding_interests for update to authenticated using(tn_is_staff()) with check(tn_is_staff());
grant select,insert,update on public.tn_partner_funding_interests to authenticated;

create table if not exists public.tn_partner_resource_matches (
 id uuid primary key default gen_random_uuid(),
 need_id uuid not null references public.tn_partner_community_needs(id) on delete cascade,
 resource_listing_id uuid not null references public.tn_partner_resource_listings(id) on delete cascade,
 requesting_organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 offering_organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 proposed_by uuid not null references auth.users(id),
 message text not null check(char_length(btrim(message)) between 10 and 2500),
 status text not null default 'proposed' check(status in ('proposed','accepted','declined','withdrawn','fulfilled')),
 response_note text check(response_note is null or char_length(response_note)<=2000),
 responded_by uuid references auth.users(id),
 responded_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint tn_partner_resource_matches_distinct_orgs check(requesting_organization_id<>offering_organization_id),
 unique(need_id,resource_listing_id)
);
create index if not exists tn_partner_resource_matches_requester_idx on public.tn_partner_resource_matches(requesting_organization_id,status,created_at desc);
create index if not exists tn_partner_resource_matches_provider_idx on public.tn_partner_resource_matches(offering_organization_id,status,created_at desc);
alter table public.tn_partner_resource_matches enable row level security;
create policy tn_partner_resource_matches_participant_read on public.tn_partner_resource_matches for select to authenticated using(tn_is_staff() or exists(select 1 from public.tn_partner_members m where m.organization_id in(tn_partner_resource_matches.requesting_organization_id,tn_partner_resource_matches.offering_organization_id) and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_resource_matches_provider_insert on public.tn_partner_resource_matches for insert to authenticated with check(status='proposed' and proposed_by=(select auth.uid()) and responded_by is null and responded_at is null and exists(select 1 from public.tn_partner_resource_listings l join public.tn_partner_community_needs n on n.id=tn_partner_resource_matches.need_id where l.id=tn_partner_resource_matches.resource_listing_id and l.organization_id=tn_partner_resource_matches.offering_organization_id and n.organization_id=tn_partner_resource_matches.requesting_organization_id and l.listing_type='offer' and l.status='published' and n.status='published' and (n.visibility='public' or n.visibility='network_only') and l.resource_category=case n.need_category when 'venue' then 'venue_space' when 'food_and_supplies' then 'materials' else n.need_category end) and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_resource_matches.offering_organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')));
create policy tn_partner_resource_matches_requester_response on public.tn_partner_resource_matches for update to authenticated using(exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_resource_matches.requesting_organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator'))) with check(status in ('accepted','declined') and responded_by=(select auth.uid()) and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_resource_matches.requesting_organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')));
create policy tn_partner_resource_matches_provider_update on public.tn_partner_resource_matches for update to authenticated using(exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_resource_matches.offering_organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator'))) with check(status in ('withdrawn','fulfilled') and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_resource_matches.offering_organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')));
create policy tn_partner_resource_matches_staff_manage on public.tn_partner_resource_matches for all to authenticated using(tn_is_staff()) with check(tn_is_staff());
grant select,insert,update on public.tn_partner_resource_matches to authenticated;