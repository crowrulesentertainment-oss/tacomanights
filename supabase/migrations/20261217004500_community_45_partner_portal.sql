-- Community 45.0: Regional Partnership Portal & Organization Self-Service
-- Existing organization membership remains the source of truth.
create table if not exists public.tn_partner_portal_invitations_45 (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 invitee_email text not null,
 member_role text not null default 'member' check (member_role in ('member','administrator','primary_contact')),
 status text not null default 'pending' check (status in ('pending','accepted','declined','revoked','expired')),
 invited_by uuid not null references auth.users(id),
 accepted_by uuid references auth.users(id),
 accepted_at timestamptz,
 expires_at timestamptz not null default (now() + interval '14 days'),
 created_at timestamptz not null default now(),
 constraint tn_partner_portal_invite_email_check check (length(trim(invitee_email)) between 5 and 254),
 constraint tn_partner_portal_invite_accept_check check ((status <> 'accepted') or (accepted_by is not null and accepted_at is not null))
);
create unique index if not exists tn_partner_portal_pending_invite_unique on public.tn_partner_portal_invitations_45 (organization_id, lower(invitee_email)) where status = 'pending';
create table if not exists public.tn_partner_progress_reports_45 (
 id uuid primary key default gen_random_uuid(),
 project_id uuid not null references public.tn_gov_joint_projects_44(id) on delete cascade,
 partner_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 task_id uuid references public.tn_gov_joint_project_tasks_44(id) on delete set null,
 milestone_id uuid references public.tn_gov_joint_project_milestones_44(id) on delete set null,
 report_title text not null,
 report_body text not null,
 progress_percent integer not null default 0 check (progress_percent between 0 and 100),
 evidence_url text,
 status text not null default 'submitted' check (status in ('submitted','under_review','approved','changes_requested','rejected')),
 submitted_by uuid not null references auth.users(id),
 reviewed_by uuid references auth.users(id),
 reviewed_at timestamptz,
 reviewer_note text,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint tn_partner_progress_report_title_check check (length(trim(report_title)) between 3 and 160),
 constraint tn_partner_progress_report_body_check check (length(trim(report_body)) between 10 and 5000),
 constraint tn_partner_progress_report_evidence_check check (evidence_url is null or evidence_url ~* '^https?://')
);
create index if not exists tn_partner_progress_reports_project_idx on public.tn_partner_progress_reports_45(project_id,created_at desc);
create index if not exists tn_partner_progress_reports_partner_idx on public.tn_partner_progress_reports_45(partner_id,created_at desc);
alter table public.tn_partner_portal_invitations_45 enable row level security;
alter table public.tn_partner_progress_reports_45 enable row level security;
drop policy if exists "Partner portal invitations staff manage" on public.tn_partner_portal_invitations_45;
create policy "Partner portal invitations staff manage" on public.tn_partner_portal_invitations_45 for all to authenticated using (public.tn_is_staff()) with check (public.tn_is_staff());
drop policy if exists "Invitees read own invitations" on public.tn_partner_portal_invitations_45;
create policy "Invitees read own invitations" on public.tn_partner_portal_invitations_45 for select to authenticated using (lower(invitee_email)=lower(coalesce(auth.jwt()->>'email','')));
drop policy if exists "Invitees accept or decline own invitations" on public.tn_partner_portal_invitations_45;
create policy "Invitees accept or decline own invitations" on public.tn_partner_portal_invitations_45 for update to authenticated using (lower(invitee_email)=lower(coalesce(auth.jwt()->>'email','')) and status='pending' and expires_at>now()) with check (lower(invitee_email)=lower(coalesce(auth.jwt()->>'email','')) and status in ('accepted','declined') and accepted_by=auth.uid());
revoke update on public.tn_partner_portal_invitations_45 from authenticated;
grant select,insert on public.tn_partner_portal_invitations_45 to authenticated;
grant update(status,accepted_by,accepted_at) on public.tn_partner_portal_invitations_45 to authenticated;
drop policy if exists "Accepted invite creates own partner membership" on public.tn_partner_members;
create policy "Accepted invite creates own partner membership" on public.tn_partner_members for insert to authenticated with check (user_id=auth.uid() and lower(coalesce(contact_email,''))=lower(coalesce(auth.jwt()->>'email','')) and status='active' and member_role='member' and exists (select 1 from public.tn_partner_portal_invitations_45 i where i.organization_id=tn_partner_members.organization_id and lower(i.invitee_email)=lower(coalesce(auth.jwt()->>'email','')) and i.status='accepted' and i.accepted_by=auth.uid()));
drop policy if exists "Partner members read own organization roster" on public.tn_partner_members;
create policy "Partner members read own organization roster" on public.tn_partner_members for select to authenticated using (exists (select 1 from public.tn_partner_members self where self.organization_id=tn_partner_members.organization_id and self.user_id=auth.uid() and self.status='active'));
drop policy if exists "Partner organizations read assigned joint projects" on public.tn_gov_joint_projects_44;
create policy "Partner organizations read assigned joint projects" on public.tn_gov_joint_projects_44 for select to authenticated using (exists (select 1 from public.tn_gov_joint_project_partners_44 jp join public.tn_partner_members m on m.organization_id=jp.partner_id where jp.project_id=tn_gov_joint_projects_44.id and m.user_id=auth.uid() and m.status='active'));
drop policy if exists "Partner members view accepted project assignments" on public.tn_gov_joint_project_partners_44;
create policy "Partner members view accepted project assignments" on public.tn_gov_joint_project_partners_44 for select to authenticated using (exists (select 1 from public.tn_partner_members m where m.organization_id=tn_gov_joint_project_partners_44.partner_id and m.user_id=auth.uid() and m.status='active'));
drop policy if exists "Partner members respond to project invitations" on public.tn_gov_joint_project_partners_44;
create policy "Partner members respond to project invitations" on public.tn_gov_joint_project_partners_44 for update to authenticated using (exists (select 1 from public.tn_partner_members m where m.organization_id=tn_gov_joint_project_partners_44.partner_id and m.user_id=auth.uid() and m.status='active')) with check (participation_status in ('confirmed','declined') and exists (select 1 from public.tn_partner_members m where m.organization_id=tn_gov_joint_project_partners_44.partner_id and m.user_id=auth.uid() and m.status='active'));
revoke update on public.tn_gov_joint_project_partners_44 from authenticated;
grant update(participation_status) on public.tn_gov_joint_project_partners_44 to authenticated;
drop policy if exists "Assigned partner members read project tasks" on public.tn_gov_joint_project_tasks_44;
create policy "Assigned partner members read project tasks" on public.tn_gov_joint_project_tasks_44 for select to authenticated using (partner_id is not null and exists (select 1 from public.tn_partner_members m where m.organization_id=tn_gov_joint_project_tasks_44.partner_id and m.user_id=auth.uid() and m.status='active'));
drop policy if exists "Assigned partner members update task status" on public.tn_gov_joint_project_tasks_44;
create policy "Assigned partner members update task status" on public.tn_gov_joint_project_tasks_44 for update to authenticated using (partner_id is not null and exists (select 1 from public.tn_partner_members m where m.organization_id=tn_gov_joint_project_tasks_44.partner_id and m.user_id=auth.uid() and m.status='active')) with check (partner_id is not null and exists (select 1 from public.tn_partner_members m where m.organization_id=tn_gov_joint_project_tasks_44.partner_id and m.user_id=auth.uid() and m.status='active'));
revoke update on public.tn_gov_joint_project_tasks_44 from authenticated;
grant update(status) on public.tn_gov_joint_project_tasks_44 to authenticated;
drop policy if exists "Partner organizations read assigned milestones" on public.tn_gov_joint_project_milestones_44;
create policy "Partner organizations read assigned milestones" on public.tn_gov_joint_project_milestones_44 for select to authenticated using (exists (select 1 from public.tn_gov_joint_project_partners_44 jp join public.tn_partner_members m on m.organization_id=jp.partner_id where jp.project_id=tn_gov_joint_project_milestones_44.project_id and m.user_id=auth.uid() and m.status='active'));
drop policy if exists "Partner members submit progress reports" on public.tn_partner_progress_reports_45;
create policy "Partner members submit progress reports" on public.tn_partner_progress_reports_45 for insert to authenticated with check (submitted_by=auth.uid() and status='submitted' and reviewed_by is null and reviewed_at is null and exists (select 1 from public.tn_partner_members m where m.organization_id=tn_partner_progress_reports_45.partner_id and m.user_id=auth.uid() and m.status='active') and exists (select 1 from public.tn_gov_joint_project_partners_44 p where p.project_id=tn_partner_progress_reports_45.project_id and p.partner_id=tn_partner_progress_reports_45.partner_id and p.participation_status='confirmed') and (task_id is null or exists (select 1 from public.tn_gov_joint_project_tasks_44 t where t.id=tn_partner_progress_reports_45.task_id and t.project_id=tn_partner_progress_reports_45.project_id and t.partner_id=tn_partner_progress_reports_45.partner_id)) and (milestone_id is null or exists (select 1 from public.tn_gov_joint_project_milestones_44 ms where ms.id=tn_partner_progress_reports_45.milestone_id and ms.project_id=tn_partner_progress_reports_45.project_id)));
drop policy if exists "Partner members read own organization reports" on public.tn_partner_progress_reports_45;
create policy "Partner members read own organization reports" on public.tn_partner_progress_reports_45 for select to authenticated using (exists (select 1 from public.tn_partner_members m where m.organization_id=tn_partner_progress_reports_45.partner_id and m.user_id=auth.uid() and m.status='active'));
drop policy if exists "Staff review partner progress reports" on public.tn_partner_progress_reports_45;
create policy "Staff review partner progress reports" on public.tn_partner_progress_reports_45 for all to authenticated using (public.tn_is_staff()) with check (public.tn_is_staff());
grant select,insert on public.tn_partner_progress_reports_45 to authenticated;
revoke all on public.tn_partner_progress_reports_45 from anon;
