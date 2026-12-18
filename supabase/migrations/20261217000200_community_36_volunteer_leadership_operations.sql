-- Community 36.0: Volunteer Leadership Operations
create table if not exists public.tn_vl_appointments_36 (
 id uuid primary key default gen_random_uuid(),
 volunteer_user_id uuid not null references auth.users(id) on delete cascade,
 track_id uuid references public.tn_volunteer_leadership_tracks_35(id) on delete set null,
 team_id uuid references public.community_volunteer_teams(id) on delete set null,
 organization_id uuid references public.tn_partner_organizations(id) on delete set null,
 role_title text not null check(length(trim(role_title)) between 3 and 140),
 leadership_level text not null default 'team_lead' check(leadership_level in ('team_lead','captain','coordinator','ambassador','council_member','director')),
 status text not null default 'active' check(status in ('proposed','active','on_leave','completed','ended')),
 starts_on date not null default current_date, ends_on date,
 appointment_note text not null default '',
 appointed_by uuid not null references auth.users(id) on delete restrict,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 check(ends_on is null or ends_on>=starts_on)
);
create table if not exists public.tn_vl_team_assignments_36 (
 id uuid primary key default gen_random_uuid(),
 team_id uuid not null references public.community_volunteer_teams(id) on delete cascade,
 volunteer_user_id uuid not null references auth.users(id) on delete cascade,
 appointment_id uuid references public.tn_vl_appointments_36(id) on delete set null,
 assignment_role text not null default 'member' check(length(trim(assignment_role)) between 2 and 100),
 status text not null default 'active' check(status in ('active','completed','released')),
 assigned_by uuid not null references auth.users(id) on delete restrict,
 starts_on date not null default current_date, ends_on date,
 created_at timestamptz not null default now(),
 check(ends_on is null or ends_on>=starts_on),
 unique(team_id,volunteer_user_id,status)
);
create table if not exists public.tn_vl_performance_reviews_36 (
 id uuid primary key default gen_random_uuid(),
 appointment_id uuid not null references public.tn_vl_appointments_36(id) on delete cascade,
 volunteer_user_id uuid not null references auth.users(id) on delete cascade,
 reviewer_user_id uuid not null references auth.users(id) on delete restrict,
 period_start date not null, period_end date not null,
 overall_rating integer not null check(overall_rating between 1 and 5),
 competencies jsonb not null default '{}'::jsonb check(jsonb_typeof(competencies)='object'),
 strengths text not null default '', growth_areas text not null default '',
 goals text not null default '', review_status text not null default 'draft' check(review_status in ('draft','finalized','acknowledged')),
 volunteer_response text not null default '', reviewed_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 check(period_end>=period_start)
);
create table if not exists public.tn_vl_succession_plans_36 (
 id uuid primary key default gen_random_uuid(),
 role_title text not null check(length(trim(role_title)) between 3 and 140),
 team_id uuid references public.community_volunteer_teams(id) on delete set null,
 current_holder uuid references auth.users(id) on delete set null,
 priority text not null default 'planned' check(priority in ('critical','high','planned')),
 target_date date,
 readiness_criteria text not null default '',
 transition_notes text not null default '',
 plan_status text not null default 'active' check(plan_status in ('active','on_hold','filled','archived')),
 created_by uuid not null references auth.users(id) on delete restrict,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.tn_vl_succession_candidates_36 (
 id uuid primary key default gen_random_uuid(),
 plan_id uuid not null references public.tn_vl_succession_plans_36(id) on delete cascade,
 candidate_user_id uuid not null references auth.users(id) on delete cascade,
 readiness text not null default 'developing' check(readiness in ('emerging','developing','ready_now')),
 rationale text not null default '', development_actions text not null default '',
 mentor_user_id uuid references auth.users(id) on delete set null,
 candidate_status text not null default 'identified' check(candidate_status in ('identified','in_development','ready','withdrawn')),
 created_by uuid not null references auth.users(id) on delete restrict,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 unique(plan_id,candidate_user_id)
);
create table if not exists public.tn_vl_council_sessions_36 (
 id uuid primary key default gen_random_uuid(),
 title text not null check(length(trim(title)) between 3 and 160),
 session_date timestamptz not null,
 location_or_link text not null default '',
 agenda text not null default '',
 minutes text not null default '',
 session_status text not null default 'scheduled' check(session_status in ('scheduled','completed','cancelled')),
 created_by uuid not null references auth.users(id) on delete restrict,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.tn_vl_council_actions_36 (
 id uuid primary key default gen_random_uuid(),
 session_id uuid not null references public.tn_vl_council_sessions_36(id) on delete cascade,
 action_title text not null check(length(trim(action_title)) between 3 and 180),
 action_detail text not null default '',
 owner_user_id uuid references auth.users(id) on delete set null,
 due_date date,
 action_status text not null default 'open' check(action_status in ('open','in_progress','blocked','completed')),
 created_by uuid not null references auth.users(id) on delete restrict,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index if not exists tn_vl36_appointments_user_idx on public.tn_vl_appointments_36(volunteer_user_id,status);
create index if not exists tn_vl36_appointments_team_idx on public.tn_vl_appointments_36(team_id,status);
create index if not exists tn_vl36_assignments_user_idx on public.tn_vl_team_assignments_36(volunteer_user_id,status);
create index if not exists tn_vl36_reviews_volunteer_idx on public.tn_vl_performance_reviews_36(volunteer_user_id,review_status,period_end desc);
create index if not exists tn_vl36_succession_team_idx on public.tn_vl_succession_plans_36(team_id,plan_status);
create index if not exists tn_vl36_candidates_plan_idx on public.tn_vl_succession_candidates_36(plan_id,candidate_status);
create index if not exists tn_vl36_council_date_idx on public.tn_vl_council_sessions_36(session_date desc);
create index if not exists tn_vl36_actions_session_idx on public.tn_vl_council_actions_36(session_id,action_status);
alter table public.tn_vl_appointments_36 enable row level security;
alter table public.tn_vl_team_assignments_36 enable row level security;
alter table public.tn_vl_performance_reviews_36 enable row level security;
alter table public.tn_vl_succession_plans_36 enable row level security;
alter table public.tn_vl_succession_candidates_36 enable row level security;
alter table public.tn_vl_council_sessions_36 enable row level security;
alter table public.tn_vl_council_actions_36 enable row level security;

create policy "Members and leadership view appointments" on public.tn_vl_appointments_36 for select to authenticated using(
 volunteer_user_id=(select auth.uid()) or (select crowrules_is_admin()) or exists(select 1 from public.community_volunteer_teams t where t.id=team_id and (t.team_lead=(select auth.uid()) or t.created_by=(select auth.uid())))
);
create policy "Admins create appointments" on public.tn_vl_appointments_36 for insert to authenticated with check((select crowrules_is_admin()) and appointed_by=(select auth.uid()));
create policy "Admins update appointments" on public.tn_vl_appointments_36 for update to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));
create policy "Admins delete appointments" on public.tn_vl_appointments_36 for delete to authenticated using((select crowrules_is_admin()));

create policy "Members and team leads view assignments" on public.tn_vl_team_assignments_36 for select to authenticated using(
 volunteer_user_id=(select auth.uid()) or (select crowrules_is_admin()) or exists(select 1 from public.community_volunteer_teams t where t.id=team_id and (t.team_lead=(select auth.uid()) or t.created_by=(select auth.uid())))
);
create policy "Admins and team leads assign volunteers" on public.tn_vl_team_assignments_36 for insert to authenticated with check(
 assigned_by=(select auth.uid()) and ((select crowrules_is_admin()) or exists(select 1 from public.community_volunteer_teams t where t.id=team_id and (t.team_lead=(select auth.uid()) or t.created_by=(select auth.uid()))))
);
create policy "Admins and team leads update assignments" on public.tn_vl_team_assignments_36 for update to authenticated using(
 (select crowrules_is_admin()) or exists(select 1 from public.community_volunteer_teams t where t.id=team_id and (t.team_lead=(select auth.uid()) or t.created_by=(select auth.uid())))
) with check(
 (select crowrules_is_admin()) or exists(select 1 from public.community_volunteer_teams t where t.id=team_id and (t.team_lead=(select auth.uid()) or t.created_by=(select auth.uid())))
);
create policy "Admins remove assignments" on public.tn_vl_team_assignments_36 for delete to authenticated using((select crowrules_is_admin()));

create policy "Volunteers view finalized reviews and reviewers view their work" on public.tn_vl_performance_reviews_36 for select to authenticated using(
 volunteer_user_id=(select auth.uid()) and review_status in ('finalized','acknowledged') or reviewer_user_id=(select auth.uid()) or (select crowrules_is_admin()) or exists(select 1 from public.tn_vl_appointments_36 a join public.community_volunteer_teams t on t.id=a.team_id where a.id=appointment_id and (t.team_lead=(select auth.uid()) or t.created_by=(select auth.uid())))
);
create policy "Admins and team leads create reviews" on public.tn_vl_performance_reviews_36 for insert to authenticated with check(
 reviewer_user_id=(select auth.uid()) and exists(select 1 from public.tn_vl_appointments_36 a where a.id=appointment_id and a.volunteer_user_id=tn_vl_performance_reviews_36.volunteer_user_id and ((select crowrules_is_admin()) or exists(select 1 from public.community_volunteer_teams t where t.id=a.team_id and (t.team_lead=(select auth.uid()) or t.created_by=(select auth.uid())))))
);
create policy "Admins and reviewers update reviews" on public.tn_vl_performance_reviews_36 for update to authenticated using(
 (select crowrules_is_admin()) or reviewer_user_id=(select auth.uid())
) with check(
 (select crowrules_is_admin()) or (reviewer_user_id=(select auth.uid()) and review_status in ('draft','finalized'))
);
create policy "Volunteers acknowledge finalized reviews" on public.tn_vl_performance_reviews_36 for update to authenticated using(
 volunteer_user_id=(select auth.uid()) and review_status='finalized'
) with check(volunteer_user_id=(select auth.uid()) and review_status='acknowledged');

create policy "Admins view succession plans" on public.tn_vl_succession_plans_36 for select to authenticated using((select crowrules_is_admin()));
create policy "Admins manage succession plans" on public.tn_vl_succession_plans_36 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()) and created_by=(select auth.uid()));
create policy "Candidates view own succession candidacy" on public.tn_vl_succession_candidates_36 for select to authenticated using(candidate_user_id=(select auth.uid()) or (select crowrules_is_admin()));
create policy "Admins manage succession candidates" on public.tn_vl_succession_candidates_36 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()) and created_by=(select auth.uid()));

create policy "Leadership council admins view sessions" on public.tn_vl_council_sessions_36 for select to authenticated using((select crowrules_is_admin()));
create policy "Leadership council admins manage sessions" on public.tn_vl_council_sessions_36 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()) and created_by=(select auth.uid()));
create policy "Leadership council admins view actions" on public.tn_vl_council_actions_36 for select to authenticated using((select crowrules_is_admin()));
create policy "Leadership council admins manage actions" on public.tn_vl_council_actions_36 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()) and created_by=(select auth.uid()));

grant select,insert,update,delete on public.tn_vl_appointments_36,public.tn_vl_team_assignments_36,public.tn_vl_succession_plans_36,public.tn_vl_succession_candidates_36,public.tn_vl_council_sessions_36,public.tn_vl_council_actions_36 to authenticated;
grant select,insert on public.tn_vl_performance_reviews_36 to authenticated;
grant update(overall_rating,competencies,strengths,growth_areas,goals,review_status,reviewed_at,updated_at) on public.tn_vl_performance_reviews_36 to authenticated;
grant update(review_status,volunteer_response) on public.tn_vl_performance_reviews_36 to authenticated;
