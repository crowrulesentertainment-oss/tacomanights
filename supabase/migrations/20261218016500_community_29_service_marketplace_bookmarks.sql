create table if not exists public.tn_service_marketplace_bookmarks (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 item_type text not null check (item_type in ('opportunity','need')),
 item_id uuid not null,
 created_at timestamptz not null default now(),
 constraint tn_service_marketplace_bookmarks_user_item_unique unique(user_id,item_type,item_id)
);
create index if not exists tn_service_marketplace_bookmarks_user_created_idx on public.tn_service_marketplace_bookmarks(user_id,created_at desc);
alter table public.tn_service_marketplace_bookmarks enable row level security;
revoke all on public.tn_service_marketplace_bookmarks from public,anon,authenticated;
grant select,insert,delete on public.tn_service_marketplace_bookmarks to authenticated;
create policy "Members read own service bookmarks" on public.tn_service_marketplace_bookmarks for select to authenticated using ((select auth.uid())=user_id);
create policy "Members save own service bookmarks" on public.tn_service_marketplace_bookmarks for insert to authenticated with check ((select auth.uid())=user_id);
create policy "Members remove own service bookmarks" on public.tn_service_marketplace_bookmarks for delete to authenticated using ((select auth.uid())=user_id);
