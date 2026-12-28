-- Allow approved production crew to resolve chat sender names without exposing emails.
create or replace function public.tn_get_crew_chat_directory()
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

revoke all on function public.tn_get_crew_chat_directory() from public;
grant execute on function public.tn_get_crew_chat_directory() to authenticated;
