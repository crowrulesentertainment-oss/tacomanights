do $$
begin
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='community_golden_crow_ceremony_schedule') then
  alter publication supabase_realtime add table public.community_golden_crow_ceremony_schedule;
 end if;
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='community_golden_crow_results') then
  alter publication supabase_realtime add table public.community_golden_crow_results;
 end if;
end $$;
