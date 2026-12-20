-- Tacoma Nights crew assignment progress tracking
-- Target project: tmcdmxolvsawgfnqirmy
alter table public.tn_production_assignments
  add column if not exists progress_stage text not null default 'not_started',
  add column if not exists progress_percent integer not null default 0,
  add column if not exists progress_note text,
  add column if not exists progress_updated_at timestamptz;
alter table public.tn_production_assignments
  drop constraint if exists tn_production_assignments_progress_stage_check,
  add constraint tn_production_assignments_progress_stage_check
    check (progress_stage in ('not_started','in_progress','blocked','ready_for_review')),
  drop constraint if exists tn_production_assignments_progress_percent_check,
  add constraint tn_production_assignments_progress_percent_check
    check (progress_percent between 0 and 100);
create index if not exists tn_production_assignments_progress_updated_idx
  on public.tn_production_assignments(progress_updated_at desc);
drop policy if exists "production assignments assignee progress update" on public.tn_production_assignments;
create policy "production assignments assignee progress update"
  on public.tn_production_assignments for update to authenticated
  using (assignee_id = (select auth.uid()) and status <> 'cancelled')
  with check (assignee_id = (select auth.uid()));
revoke update on public.tn_production_assignments from authenticated;
grant update (progress_stage, progress_percent, progress_note, progress_updated_at)
  on public.tn_production_assignments to authenticated;
