-- Phase 2.4 operational retry/backoff migration.
-- Applied to the CrowRules Supabase project as
-- 20261203112002_phase_2_4_clip_retry_backoff_ops.
-- Safe to re-run: columns and indexes are guarded with IF NOT EXISTS.

alter table public.tn_clip_projects
  add column if not exists next_attempt_at timestamptz,
  add column if not exists render_started_at timestamptz,
  add column if not exists render_finished_at timestamptz,
  add column if not exists last_error_at timestamptz;

create index if not exists tn_clip_projects_queue_ready_idx
  on public.tn_clip_projects (coalesce(next_attempt_at, created_at), created_at)
  where status = 'queued';

create index if not exists tn_clip_projects_status_updated_idx
  on public.tn_clip_projects (status, updated_at desc);

create or replace function private.tn_claim_clip_project()
returns setof public.tn_clip_projects
language plpgsql
security definer
set search_path = ''
as $function$
begin
  return query
  with candidate as (
    select p.id
    from public.tn_clip_projects as p
    where p.status = 'queued'
      and (p.next_attempt_at is null or p.next_attempt_at <= now())
    order by coalesce(p.next_attempt_at, p.created_at), p.created_at
    for update skip locked
    limit 1
  )
  update public.tn_clip_projects as p
  set status = 'rendering',
      render_error = null,
      render_attempts = p.render_attempts + 1,
      next_attempt_at = null,
      render_started_at = now(),
      render_finished_at = null,
      updated_at = now()
  from candidate as c
  where p.id = c.id
  returning p.*;
end;
$function$;

grant usage on schema private to service_role;
grant select, update on public.tn_clip_projects to service_role;
revoke all on function private.tn_claim_clip_project() from public, anon, authenticated;
grant execute on function private.tn_claim_clip_project() to service_role;
