create table if not exists public.tn_volunteer_member_profiles (
 user_id uuid primary key references auth.users(id) on delete cascade,
 display_name text,
 bio text not null default '',
 skills text[] not null default '{}',
 interests text[] not null default '{}',
 preferred_regions text[] not null default '{}',
 availability text[] not null default '{}',
 updated_at timestamptz not null default now(),
 constraint tn_volunteer_member_profiles_display_name_length check (display_name is null or char_length(display_name)<=80),
 constraint tn_volunteer_member_profiles_bio_length check (char_length(bio)<=600)
);
create table if not exists public.tn_volunteer_saved_searches (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 label text not null,
 query text not null default '',
 regions text[] not null default '{}',
 causes text[] not null default '{}',
 skills text[] not null default '{}',
 alert_enabled boolean not null default true,
 last_checked_at timestamptz not null default now(),
 created_at timestamptz not null default now(),
 constraint tn_volunteer_saved_searches_label_length check (char_length(label) between 2 and 80)
);
create table if not exists public.tn_volunteer_match_alerts (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 search_id uuid not null references public.tn_volunteer_saved_searches(id) on delete cascade,
 item_type text not null check (item_type in ('opportunity','need')),
 item_id uuid not null,
 item_title text not null,
 item_region text not null default '',
 created_at timestamptz not null default now(),
 constraint tn_volunteer_match_alerts_unique unique(user_id,search_id,item_type,item_id)
);
create index if not exists tn_volunteer_saved_searches_user_idx on public.tn_volunteer_saved_searches(user_id,created_at desc);
create index if not exists tn_volunteer_match_alerts_user_idx on public.tn_volunteer_match_alerts(user_id,created_at desc);
alter table public.tn_volunteer_member_profiles enable row level security;
alter table public.tn_volunteer_saved_searches enable row level security;
alter table public.tn_volunteer_match_alerts enable row level security;
revoke all on public.tn_volunteer_member_profiles,public.tn_volunteer_saved_searches,public.tn_volunteer_match_alerts from public,anon,authenticated;
grant select,insert,update on public.tn_volunteer_member_profiles to authenticated;
grant select,insert,update,delete on public.tn_volunteer_saved_searches to authenticated;
grant select,insert,delete on public.tn_volunteer_match_alerts to authenticated;
create policy "Volunteers manage own profile" on public.tn_volunteer_member_profiles for all to authenticated using ((select auth.uid())=user_id) with check ((select auth.uid())=user_id);
create policy "Volunteers read own saved searches" on public.tn_volunteer_saved_searches for select to authenticated using ((select auth.uid())=user_id);
create policy "Volunteers create own saved searches" on public.tn_volunteer_saved_searches for insert to authenticated with check ((select auth.uid())=user_id);
create policy "Volunteers update own saved searches" on public.tn_volunteer_saved_searches for update to authenticated using ((select auth.uid())=user_id) with check ((select auth.uid())=user_id);
create policy "Volunteers delete own saved searches" on public.tn_volunteer_saved_searches for delete to authenticated using ((select auth.uid())=user_id);
create policy "Volunteers read own match alerts" on public.tn_volunteer_match_alerts for select to authenticated using ((select auth.uid())=user_id);
create policy "Volunteers create own match alerts" on public.tn_volunteer_match_alerts for insert to authenticated with check ((select auth.uid())=user_id and exists(select 1 from public.tn_volunteer_saved_searches s where s.id=search_id and s.user_id=(select auth.uid())));
create policy "Volunteers delete own match alerts" on public.tn_volunteer_match_alerts for delete to authenticated using ((select auth.uid())=user_id);
