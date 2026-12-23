-- Service Marketplace member tools, private responses, and supporting indexes.
-- Reuse existing regional and volunteer systems; do not create duplicate opportunity/organization tables.

alter table public.regional_needs
  add column if not exists skills text[] not null default '{}',
  add column if not exists needed_by date;

create table if not exists public.marketplace_volunteer_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text check (display_name is null or char_length(display_name) <= 80),
  bio text not null default '' check (char_length(bio) <= 1000),
  skills text[] not null default '{}',
  interests text[] not null default '{}',
  preferred_regions text[] not null default '{}',
  availability text not null default '' check (char_length(availability) <= 500),
  updated_at timestamptz not null default now()
);

create table if not exists public.marketplace_bookmarks (
  user_id uuid not null references auth.users(id) on delete cascade,
  item_type text not null check (item_type in ('opportunity','need','organization','project')),
  item_id uuid not null,
  created_at timestamptz not null default now(),
  primary key (user_id,item_type,item_id)
);

create table if not exists public.marketplace_saved_searches (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  label text not null check (char_length(btrim(label)) between 1 and 100),
  query text not null default '' check (char_length(query) <= 160),
  regions text[] not null default '{}',
  categories text[] not null default '{}',
  skills text[] not null default '{}',
  alert_enabled boolean not null default true,
  last_checked_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

create table if not exists public.marketplace_match_alerts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  search_id uuid not null references public.marketplace_saved_searches(id) on delete cascade,
  item_type text not null check (item_type in ('opportunity','need')),
  item_id uuid not null,
  item_title text not null,
  item_region text not null default '',
  created_at timestamptz not null default now(),
  unique (user_id,search_id,item_type,item_id)
);

create table if not exists public.regional_need_responses (
  id uuid primary key default gen_random_uuid(),
  need_id uuid not null references public.regional_needs(id) on delete cascade,
  responder_id uuid not null references auth.users(id) on delete cascade,
  message text not null check (char_length(btrim(message)) between 10 and 2000),
  status text not null default 'submitted' check (status in ('submitted','accepted','declined','withdrawn')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (need_id,responder_id)
);

create index if not exists marketplace_saved_searches_user_idx
  on public.marketplace_saved_searches(user_id,created_at desc);
create index if not exists marketplace_match_alerts_user_idx
  on public.marketplace_match_alerts(user_id,created_at desc);
create index if not exists regional_need_responses_need_idx
  on public.regional_need_responses(need_id,created_at desc);
create index if not exists regional_need_responses_responder_idx
  on public.regional_need_responses(responder_id,created_at desc);
create index if not exists regional_needs_marketplace_public_idx
  on public.regional_needs(status,service_area,created_at desc);
create index if not exists volunteer_opportunities_marketplace_public_idx
  on public.volunteer_opportunities(status,is_published,created_at desc);

alter table public.marketplace_volunteer_profiles enable row level security;
alter table public.marketplace_bookmarks enable row level security;
alter table public.marketplace_saved_searches enable row level security;
alter table public.marketplace_match_alerts enable row level security;
alter table public.regional_need_responses enable row level security;

grant select,insert,update on public.marketplace_volunteer_profiles to authenticated;
grant select,insert,delete on public.marketplace_bookmarks to authenticated;
grant select,insert,update,delete on public.marketplace_saved_searches to authenticated;
grant select,insert,delete on public.marketplace_match_alerts to authenticated;
grant select,insert,update(status) on public.regional_need_responses to authenticated;

drop policy if exists marketplace_volunteer_profiles_owner_all on public.marketplace_volunteer_profiles;
create policy marketplace_volunteer_profiles_owner_all
  on public.marketplace_volunteer_profiles for all to authenticated
  using (user_id=(select auth.uid()))
  with check (user_id=(select auth.uid()));

drop policy if exists marketplace_bookmarks_owner_all on public.marketplace_bookmarks;
create policy marketplace_bookmarks_owner_all
  on public.marketplace_bookmarks for all to authenticated
  using (user_id=(select auth.uid()))
  with check (user_id=(select auth.uid()));

drop policy if exists marketplace_saved_searches_owner_all on public.marketplace_saved_searches;
create policy marketplace_saved_searches_owner_all
  on public.marketplace_saved_searches for all to authenticated
  using (user_id=(select auth.uid()))
  with check (user_id=(select auth.uid()));

drop policy if exists marketplace_match_alerts_owner_read on public.marketplace_match_alerts;
create policy marketplace_match_alerts_owner_read
  on public.marketplace_match_alerts for select to authenticated
  using (user_id=(select auth.uid()));

drop policy if exists marketplace_match_alerts_owner_insert on public.marketplace_match_alerts;
create policy marketplace_match_alerts_owner_insert
  on public.marketplace_match_alerts for insert to authenticated
  with check (
    user_id=(select auth.uid())
    and exists (
      select 1 from public.marketplace_saved_searches s
      where s.id=search_id and s.user_id=(select auth.uid())
    )
  );

drop policy if exists regional_need_responses_participant_read on public.regional_need_responses;
create policy regional_need_responses_participant_read
  on public.regional_need_responses for select to authenticated
  using (
    responder_id=(select auth.uid())
    or exists (
      select 1 from public.regional_needs n
      where n.id=need_id
        and (n.submitted_by=(select auth.uid()) or private.is_org_manager(n.organization_id))
    )
  );

drop policy if exists regional_need_responses_member_insert on public.regional_need_responses;
create policy regional_need_responses_member_insert
  on public.regional_need_responses for insert to authenticated
  with check (
    responder_id=(select auth.uid())
    and status='submitted'
    and exists (
      select 1 from public.regional_needs n
      where n.id=need_id and n.status='verified'
        and n.submitted_by<>(select auth.uid())
        and not private.is_org_manager(n.organization_id)
    )
  );

drop policy if exists regional_need_responses_owner_decide on public.regional_need_responses;
create policy regional_need_responses_owner_decide
  on public.regional_need_responses for update to authenticated
  using (
    exists (
      select 1 from public.regional_needs n
      where n.id=need_id
        and (n.submitted_by=(select auth.uid()) or private.is_org_manager(n.organization_id))
    )
  )
  with check (
    status in ('accepted','declined')
    and exists (
      select 1 from public.regional_needs n
      where n.id=need_id
        and (n.submitted_by=(select auth.uid()) or private.is_org_manager(n.organization_id))
    )
  );

drop policy if exists regional_need_responses_member_withdraw on public.regional_need_responses;
create policy regional_need_responses_member_withdraw
  on public.regional_need_responses for update to authenticated
  using (responder_id=(select auth.uid()) and status='submitted')
  with check (responder_id=(select auth.uid()) and status='withdrawn');

comment on table public.marketplace_volunteer_profiles is 'Private marketplace matching profile; readable and writable only by its owner.';
comment on table public.marketplace_bookmarks is 'Private saved marketplace listings owned by each member.';
comment on table public.marketplace_saved_searches is 'Private saved filters and in-app matching preferences.';
comment on table public.marketplace_match_alerts is 'Private snapshots of new listings matching a member saved search.';
comment on table public.regional_need_responses is 'Private member offers to help with verified regional needs; visible only to responder and need coordinator.';
