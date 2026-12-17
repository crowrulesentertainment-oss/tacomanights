-- Tacoma Nights Community 2.0 membership data and moderation audit.
-- Existing community_reactions, community_saves, community_follows,
-- community_achievements, community_member_achievements and community_announcements
-- are retained and secured; these tables complete block/mention/audit workflows.

create table if not exists public.community_member_blocks (
  id uuid primary key default gen_random_uuid(),
  blocker_id uuid not null references auth.users(id) on delete cascade,
  blocked_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint community_member_blocks_no_self check (blocker_id <> blocked_id),
  constraint community_member_blocks_unique unique (blocker_id, blocked_id)
);
create table if not exists public.community_moderation_actions (
  id uuid primary key default gen_random_uuid(),
  moderator_id uuid not null references auth.users(id) on delete restrict,
  target_type text not null check (target_type in ('post','comment','member','announcement')),
  target_id uuid not null,
  action text not null check (action in ('hide','remove','restore','warn','suspend','unsuspend','pin','unpin','resolve_report')),
  reason text not null default '',
  created_at timestamptz not null default now()
);
create table if not exists public.community_post_mentions (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.community_posts(id) on delete cascade,
  comment_id uuid references public.community_comments(id) on delete cascade,
  mentioned_user_id uuid not null references auth.users(id) on delete cascade,
  mentioned_by uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint community_post_mentions_target check (post_id is not null)
);
create index if not exists community_reactions_post_idx on public.community_reactions(post_id);
create index if not exists community_saves_user_idx on public.community_saves(user_id, created_at desc);
create index if not exists community_follows_followed_idx on public.community_follows(followed_id);
create index if not exists community_member_achievements_user_idx on public.community_member_achievements(user_id, awarded_at desc);
create index if not exists community_moderation_actions_created_idx on public.community_moderation_actions(created_at desc);
create index if not exists community_post_mentions_user_idx on public.community_post_mentions(mentioned_user_id, created_at desc);

alter table public.community_member_blocks enable row level security;
alter table public.community_moderation_actions enable row level security;
alter table public.community_post_mentions enable row level security;

drop policy if exists "Members manage their own blocks" on public.community_member_blocks;
create policy "Members manage their own blocks" on public.community_member_blocks for all to authenticated
using ((select auth.uid()) = blocker_id) with check ((select auth.uid()) = blocker_id);
drop policy if exists "Moderators read moderation activity" on public.community_moderation_actions;
create policy "Moderators read moderation activity" on public.community_moderation_actions for select to authenticated
using ((select public.crowrules_is_admin()));
drop policy if exists "Moderators create moderation activity" on public.community_moderation_actions;
create policy "Moderators create moderation activity" on public.community_moderation_actions for insert to authenticated
with check ((select public.crowrules_is_admin()) and moderator_id = (select auth.uid()));
drop policy if exists "Members read their mentions" on public.community_post_mentions;
create policy "Members read their mentions" on public.community_post_mentions for select to authenticated
using (mentioned_user_id = (select auth.uid()) or mentioned_by = (select auth.uid()));
drop policy if exists "Members create mentions as themselves" on public.community_post_mentions;
create policy "Members create mentions as themselves" on public.community_post_mentions for insert to authenticated
with check (mentioned_by = (select auth.uid()));

drop policy if exists "Members read community reactions" on public.community_reactions;
create policy "Members read community reactions" on public.community_reactions for select to authenticated using (true);
drop policy if exists "Public read community reaction counts" on public.community_reactions;
create policy "Public read community reaction counts" on public.community_reactions for select to anon using (true);
drop policy if exists "Members remove own reactions" on public.community_reactions;
create policy "Members remove own reactions" on public.community_reactions for delete to authenticated
using (user_id = (select auth.uid()));

grant select on public.community_reactions to anon, authenticated;
grant select, insert, delete on public.community_member_blocks to authenticated;
grant select, insert on public.community_moderation_actions to authenticated;
grant select, insert on public.community_post_mentions to authenticated;
