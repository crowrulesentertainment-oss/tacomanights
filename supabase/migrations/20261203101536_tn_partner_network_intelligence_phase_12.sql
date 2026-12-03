-- Phase 12: partner network intelligence foundation
create table if not exists public.tn_partner_initiative_milestones (
 id uuid primary key default gen_random_uuid(), initiative_id uuid not null references public.tn_partner_joint_initiatives(id) on delete cascade,
 title text not null check(char_length(title) between 3 and 180), description text not null default '' check(char_length(description)<=3000),
 due_at timestamptz, status text not null default 'planned' check(status in('planned','in_progress','blocked','completed')),
 sort_order integer not null default 0, created_by uuid not null references auth.users(id), completed_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.tn_partner_initiative_public_results (
 id uuid primary key default gen_random_uuid(), initiative_id uuid not null unique references public.tn_partner_joint_initiatives(id) on delete cascade,
 public_slug text not null unique check(public_slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$'),
 title text not null check(char_length(title) between 5 and 180), summary text not null check(char_length(summary) between 30 and 5000),
 story text not null default '' check(char_length(story)<=12000), region text not null default 'Tacoma & Pierce County' check(char_length(region)<=120),
 category text not null default 'Community initiative' check(char_length(category)<=120), participating_organizations text[] not null default '{}',
 impact_metrics jsonb not null default '{}'::jsonb check(jsonb_typeof(impact_metrics)='object'),
 evidence_notes text not null default '' check(char_length(evidence_notes)<=3000),
 status text not null default 'pending_review' check(status in('draft','pending_review','approved','rejected')),
 submitted_by uuid not null references auth.users(id), reviewed_by uuid references auth.users(id), reviewed_at timestamptz, published_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.tn_partner_community_needs (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 title text not null check(char_length(title) between 5 and 180), description text not null check(char_length(description) between 20 and 3000),
 need_category text not null check(need_category in('volunteers','funding','equipment','venue','transportation','professional_skills','food_and_supplies','other')),
 region text not null default 'Tacoma & Pierce County' check(char_length(region)<=120),
 urgency text not null default 'normal' check(urgency in('low','normal','high','urgent')),
 visibility text not null default 'public' check(visibility in('public','network_only')),
 status text not null default 'pending_review' check(status in('pending_review','published','fulfilled','closed','rejected')),
 contact_url text check(contact_url is null or contact_url ~* '^https://'),
 submitted_by uuid not null references auth.users(id), reviewed_by uuid references auth.users(id), reviewed_at timestamptz, published_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.tn_partner_annual_impact_reports (
 id uuid primary key default gen_random_uuid(), report_year integer not null unique check(report_year between 2020 and 2100),
 title text not null check(char_length(title) between 5 and 180), executive_summary text not null check(char_length(executive_summary) between 50 and 6000),
 methodology text not null default '' check(char_length(methodology)<=6000), regional_highlights jsonb not null default '[]'::jsonb check(jsonb_typeof(regional_highlights)='array'),
 metrics jsonb not null default '{}'::jsonb check(jsonb_typeof(metrics)='object'), status text not null default 'draft' check(status in('draft','published','archived')),
 created_by uuid not null references auth.users(id), published_by uuid references auth.users(id), published_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index if not exists tn_partner_milestones_initiative_due_idx on public.tn_partner_initiative_milestones(initiative_id,due_at);
create index if not exists tn_partner_public_results_status_date_idx on public.tn_partner_initiative_public_results(status,published_at desc);
create index if not exists tn_partner_needs_public_region_idx on public.tn_partner_community_needs(status,visibility,region,created_at desc);
create index if not exists tn_partner_annual_reports_status_year_idx on public.tn_partner_annual_impact_reports(status,report_year desc);
alter table public.tn_partner_initiative_milestones enable row level security;
alter table public.tn_partner_initiative_public_results enable row level security;
alter table public.tn_partner_community_needs enable row level security;
alter table public.tn_partner_annual_impact_reports enable row level security;
create policy tn_partner_milestones_participant_read on public.tn_partner_initiative_milestones for select to authenticated using(tn_is_staff() or exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in(i.organization_a_id,i.organization_b_id) where i.id=tn_partner_initiative_milestones.initiative_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_milestones_participant_insert on public.tn_partner_initiative_milestones for insert to authenticated with check(created_by=(select auth.uid()) and exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in(i.organization_a_id,i.organization_b_id) where i.id=tn_partner_initiative_milestones.initiative_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in('primary_contact','administrator')));
create policy tn_partner_milestones_participant_update on public.tn_partner_initiative_milestones for update to authenticated using(tn_is_staff() or exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in(i.organization_a_id,i.organization_b_id) where i.id=tn_partner_initiative_milestones.initiative_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in('primary_contact','administrator'))) with check(tn_is_staff() or exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in(i.organization_a_id,i.organization_b_id) where i.id=tn_partner_initiative_milestones.initiative_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in('primary_contact','administrator')));
create policy tn_partner_public_results_read on public.tn_partner_initiative_public_results for select to anon,authenticated using(status='approved' or tn_is_staff() or exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in(i.organization_a_id,i.organization_b_id) where i.id=tn_partner_initiative_public_results.initiative_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_public_results_insert on public.tn_partner_initiative_public_results for insert to authenticated with check(submitted_by=(select auth.uid()) and status in('draft','pending_review') and exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in(i.organization_a_id,i.organization_b_id) where i.id=tn_partner_initiative_public_results.initiative_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in('primary_contact','administrator')));
create policy tn_partner_public_results_update on public.tn_partner_initiative_public_results for update to authenticated using(tn_is_staff() or(status in('draft','rejected') and exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in(i.organization_a_id,i.organization_b_id) where i.id=tn_partner_initiative_public_results.initiative_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in('primary_contact','administrator')))) with check(tn_is_staff() or(submitted_by=(select auth.uid()) and status in('draft','pending_review') and exists(select 1 from public.tn_partner_joint_initiatives i join public.tn_partner_members m on m.organization_id in(i.organization_a_id,i.organization_b_id) where i.id=tn_partner_initiative_public_results.initiative_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in('primary_contact','administrator'))));
create policy tn_partner_needs_public_read on public.tn_partner_community_needs for select to anon,authenticated using((status in('published','fulfilled') and visibility='public') or tn_is_staff() or exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_community_needs.organization_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_needs_member_insert on public.tn_partner_community_needs for insert to authenticated with check(submitted_by=(select auth.uid()) and status='pending_review' and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_community_needs.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in('primary_contact','administrator')));
create policy tn_partner_needs_update on public.tn_partner_community_needs for update to authenticated using(tn_is_staff() or(status in('pending_review','rejected') and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_community_needs.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in('primary_contact','administrator')))) with check(tn_is_staff() or(submitted_by=(select auth.uid()) and status in('pending_review','rejected') and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_community_needs.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in('primary_contact','administrator'))));
create policy tn_partner_annual_reports_public_read on public.tn_partner_annual_impact_reports for select to anon,authenticated using(status='published' or tn_is_staff());
create policy tn_partner_annual_reports_staff_manage on public.tn_partner_annual_impact_reports for all to authenticated using(tn_is_staff()) with check(tn_is_staff());
grant select,insert,update on public.tn_partner_initiative_milestones to authenticated;
grant select,insert,update on public.tn_partner_initiative_public_results to authenticated;
grant select,insert,update on public.tn_partner_community_needs to authenticated;
grant select,insert,update on public.tn_partner_annual_impact_reports to authenticated;
grant select on public.tn_partner_initiative_public_results to anon;
grant select on public.tn_partner_community_needs to anon;
grant select on public.tn_partner_annual_impact_reports to anon;