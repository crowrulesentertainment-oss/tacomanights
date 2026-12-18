create or replace function private.tn_production_is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select
    (select auth.uid()) is not null
    and (
      public.tn_is_admin()
      or exists (
        select 1
        from public.tn_production_profiles p
        where p.id = (select auth.uid())
          and p.role in ('super_admin','admin','executive_producer','producer')
      )
    );
$$;

do $$
declare
  t record;
begin
  for t in
    select c.relname
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind = 'r'
      and c.relrowsecurity
      and (c.relname like 'tacoma_nights_%' or c.relname like 'tn\_%' escape '\')
      and c.relname <> 'tn_memberships'
  loop
    execute format('drop policy if exists %I on public.%I', 'tn_main_admin_all', t.relname);
    execute format(
      'create policy %I on public.%I for all to authenticated using ((select public.tn_is_admin())) with check ((select public.tn_is_admin()))',
      'tn_main_admin_all', t.relname
    );
  end loop;
end;
$$;