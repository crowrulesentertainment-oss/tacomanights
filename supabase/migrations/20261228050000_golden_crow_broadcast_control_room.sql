create table if not exists public.community_golden_crow_broadcast_control (
  award_year integer primary key references public.community_golden_crow_seasons(award_year) on delete cascade,
  show_status text not null default 'standby' check (show_status in ('standby','live','paused','complete')),
  current_segment_id uuid references public.community_golden_crow_ceremony_schedule(id) on delete set null,
  featured_result_id uuid references public.community_golden_crow_results(id) on delete set null,
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);
alter table public.community_golden_crow_broadcast_control enable row level security;
grant select on public.community_golden_crow_broadcast_control to anon, authenticated;
grant insert, update, delete on public.community_golden_crow_broadcast_control to authenticated;
drop policy if exists golden_crow_broadcast_public_read on public.community_golden_crow_broadcast_control;
create policy golden_crow_broadcast_public_read on public.community_golden_crow_broadcast_control
 for select to anon, authenticated using (true);
drop policy if exists golden_crow_broadcast_admin_manage on public.community_golden_crow_broadcast_control;
create policy golden_crow_broadcast_admin_manage on public.community_golden_crow_broadcast_control
 for all to authenticated using (public.tn_is_admin()) with check (public.tn_is_admin());
do $$
begin
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='community_golden_crow_broadcast_control') then
  alter publication supabase_realtime add table public.community_golden_crow_broadcast_control;
 end if;
end $$;