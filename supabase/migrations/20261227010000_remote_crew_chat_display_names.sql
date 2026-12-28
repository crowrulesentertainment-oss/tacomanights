-- Expose only approved crew display names to authenticated production chat members.
-- The privileged lookup stays in a non-exposed schema; the public RPC is invoker-mode.
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

create or replace function private.tn_get_crew_chat_directory()
returns table(id uuid, display_name text)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.display_name
  from public.tn_production_profiles p
  where p.role in ('crew', 'producer', 'admin')
    and auth.uid() is not null
    and exists (
      select 1
      from public.tn_production_profiles me
      where me.id = auth.uid()
        and me.role in ('crew', 'producer', 'admin')
    )
  order by p.display_name;
$$;

revoke all on function private.tn_get_crew_chat_directory() from public;
grant execute on function private.tn_get_crew_chat_directory() to authenticated;

create or replace function public.tn_get_crew_chat_directory()
returns table(id uuid, display_name text)
language sql
stable
security invoker
set search_path = ''
as $$
  select * from private.tn_get_crew_chat_directory();
$$;

revoke all on function public.tn_get_crew_chat_directory() from public;
grant execute on function public.tn_get_crew_chat_directory() to authenticated;
