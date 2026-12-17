-- Member mute preferences for Tacoma Nights Community 2.0.
create table if not exists public.community_member_mutes (
  id uuid primary key default gen_random_uuid(),
  muter_id uuid not null references auth.users(id) on delete cascade,
  muted_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint community_member_mutes_no_self check (muter_id <> muted_id),
  constraint community_member_mutes_unique unique (muter_id, muted_id)
);
alter table public.community_member_mutes enable row level security;
drop policy if exists "Members manage their own mutes" on public.community_member_mutes;
create policy "Members manage their own mutes" on public.community_member_mutes for all to authenticated
using ((select auth.uid()) = muter_id) with check ((select auth.uid()) = muter_id);
grant select, insert, delete on public.community_member_mutes to authenticated;
