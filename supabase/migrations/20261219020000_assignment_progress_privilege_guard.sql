-- Preserve Mission Control producer/admin assignment editing while protecting crew-owned assignments.
create or replace function private.tn_guard_assignment_progress_only()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if old.assignee_id = (select auth.uid())
     and not public.tn_is_site_admin()
     and not public.tn_mc_has_page_access('tools', 'update') then
    if (to_jsonb(new) - array['progress_stage','progress_percent','progress_note','progress_updated_at'])
       is distinct from
       (to_jsonb(old) - array['progress_stage','progress_percent','progress_note','progress_updated_at']) then
      raise exception 'Crew members may update progress fields only on their own assignments';
    end if;
  end if;
  return new;
end;
$$;
drop trigger if exists tn_guard_assignment_progress_only on public.tn_production_assignments;
create trigger tn_guard_assignment_progress_only
before update on public.tn_production_assignments
for each row execute function private.tn_guard_assignment_progress_only();
grant update on public.tn_production_assignments to authenticated;
