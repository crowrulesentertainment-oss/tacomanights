-- Permit approved production crew to submit an unassigned segment against an existing episode.
-- Existing assignment-bound uploads retain their original ownership and episode checks.
drop policy if exists "production uploads owner insert" on public.tn_production_uploads;
create policy "production uploads owner insert"
on public.tn_production_uploads
for insert
to authenticated
with check (
  uploader_id = (select auth.uid())
  and exists (
    select 1 from public.tn_production_profiles p
    where p.id = (select auth.uid()) and p.role in ('crew','producer','admin')
  )
  and (
    (
      assignment_id is not null
      and exists (
        select 1 from public.tn_production_assignments a
        where a.id = assignment_id
          and a.assignee_id = (select auth.uid())
          and a.episode_id = tn_production_uploads.episode_id
      )
    )
    or
    (
      assignment_id is null
      and exists (
        select 1 from public.tn_production_episodes e
        where e.id = tn_production_uploads.episode_id
      )
    )
  )
);
