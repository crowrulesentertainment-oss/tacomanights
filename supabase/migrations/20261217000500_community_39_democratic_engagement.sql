-- Community 39.0: democratic participation and participatory budgeting
create table if not exists public.tn_gov_consultations_39 (
 id uuid primary key default gen_random_uuid(), title text not null, topic text not null,
 description text not null, questions jsonb not null default '[]'::jsonb,
 opens_at timestamptz, closes_at timestamptz, campaign_status text not null default 'draft'
 check (campaign_status in ('draft','published','closed','archived')),
 created_by uuid references auth.users(id), published_at timestamptz, created_at timestamptz not null default now(),
 constraint tn_gov_consultations_39_questions_array check (jsonb_typeof(questions)='array')
);
create table if not exists public.tn_gov_consultation_responses_39 (
 id uuid primary key default gen_random_uuid(), consultation_id uuid not null references public.tn_gov_consultations_39(id) on delete cascade,
 respondent_user_id uuid not null references auth.users(id), answers jsonb not null default '{}'::jsonb,
 submitted_at timestamptz not null default now(), unique(consultation_id,respondent_user_id),
 constraint tn_gov_consultation_responses_39_answers_object check (jsonb_typeof(answers)='object')
);
create table if not exists public.tn_gov_proposals_39 (
 id uuid primary key default gen_random_uuid(), proposal_number bigint generated always as identity,
 proposer_user_id uuid not null references auth.users(id), title text not null, category text not null,
 problem_statement text not null, proposed_action text not null, expected_impact text,
 estimated_cost numeric(12,2) check (estimated_cost is null or estimated_cost>=0),
 proposal_status text not null default 'submitted' check (proposal_status in ('submitted','reviewing','qualified','open_for_voting','approved','declined','in_progress','completed','archived')),
 public_summary text, admin_notes text, reviewed_by uuid references auth.users(id), reviewed_at timestamptz,
 published_at timestamptz, created_at timestamptz not null default now()
);
create table if not exists public.tn_gov_budgets_39 (
 id uuid primary key default gen_random_uuid(), title text not null, fiscal_period text not null,
 description text not null, total_funding numeric(12,2) not null check(total_funding>=0),
 per_member_limit numeric(12,2) not null check(per_member_limit>0),
 opens_at timestamptz, closes_at timestamptz,
 budget_status text not null default 'draft' check (budget_status in ('draft','published','voting','closed','archived')),
 created_by uuid references auth.users(id), published_at timestamptz, created_at timestamptz not null default now()
);
create table if not exists public.tn_gov_budget_allocations_39 (
 id uuid primary key default gen_random_uuid(), budget_id uuid not null references public.tn_gov_budgets_39(id) on delete cascade,
 proposal_id uuid not null references public.tn_gov_proposals_39(id) on delete cascade,
 voter_user_id uuid not null references auth.users(id), allocated_amount numeric(12,2) not null check(allocated_amount>0),
 submitted_at timestamptz not null default now(), unique(budget_id,proposal_id,voter_user_id)
);
create table if not exists public.tn_gov_budget_outcomes_39 (
 id uuid primary key default gen_random_uuid(), budget_id uuid not null references public.tn_gov_budgets_39(id) on delete cascade,
 proposal_id uuid not null references public.tn_gov_proposals_39(id) on delete cascade,
 approved_amount numeric(12,2) not null check(approved_amount>=0), outcome_status text not null
 check(outcome_status in ('funded','partially_funded','not_funded')),
 public_rationale text, published_at timestamptz not null default now(), published_by uuid references auth.users(id),
 unique(budget_id,proposal_id)
);
alter table public.tn_gov_consultations_39 enable row level security;
alter table public.tn_gov_consultation_responses_39 enable row level security;
alter table public.tn_gov_proposals_39 enable row level security;
alter table public.tn_gov_budgets_39 enable row level security;
alter table public.tn_gov_budget_allocations_39 enable row level security;
alter table public.tn_gov_budget_outcomes_39 enable row level security;
drop policy if exists "39 published consultations public" on public.tn_gov_consultations_39;
create policy "39 published consultations public" on public.tn_gov_consultations_39 for select to anon,authenticated using (campaign_status in ('published','closed') or (select public.crowrules_is_admin()));
drop policy if exists "39 admins manage consultations" on public.tn_gov_consultations_39;
create policy "39 admins manage consultations" on public.tn_gov_consultations_39 for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()));
drop policy if exists "39 own consultation response" on public.tn_gov_consultation_responses_39;
create policy "39 own consultation response" on public.tn_gov_consultation_responses_39 for select to authenticated using (respondent_user_id=(select auth.uid()) or (select public.crowrules_is_admin()));
drop policy if exists "39 submit consultation response" on public.tn_gov_consultation_responses_39;
create policy "39 submit consultation response" on public.tn_gov_consultation_responses_39 for insert to authenticated with check (respondent_user_id=(select auth.uid()) and exists(select 1 from public.tn_gov_consultations_39 c where c.id=consultation_id and c.campaign_status='published' and (c.opens_at is null or c.opens_at<=now()) and (c.closes_at is null or c.closes_at>=now())));
drop policy if exists "39 admins manage consultation responses" on public.tn_gov_consultation_responses_39;
create policy "39 admins manage consultation responses" on public.tn_gov_consultation_responses_39 for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()));
drop policy if exists "39 public approved proposals" on public.tn_gov_proposals_39;
create policy "39 public approved proposals" on public.tn_gov_proposals_39 for select to anon,authenticated using (proposal_status in ('qualified','open_for_voting','approved','in_progress','completed') or proposer_user_id=(select auth.uid()) or (select public.crowrules_is_admin()));
drop policy if exists "39 members submit proposals" on public.tn_gov_proposals_39;
create policy "39 members submit proposals" on public.tn_gov_proposals_39 for insert to authenticated with check (proposer_user_id=(select auth.uid()) and proposal_status='submitted' and reviewed_by is null and reviewed_at is null and published_at is null and admin_notes is null);
drop policy if exists "39 admins manage proposals" on public.tn_gov_proposals_39;
create policy "39 admins manage proposals" on public.tn_gov_proposals_39 for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()));
drop policy if exists "39 public budgets" on public.tn_gov_budgets_39;
create policy "39 public budgets" on public.tn_gov_budgets_39 for select to anon,authenticated using (budget_status in ('published','voting','closed') or (select public.crowrules_is_admin()));
drop policy if exists "39 admins manage budgets" on public.tn_gov_budgets_39;
create policy "39 admins manage budgets" on public.tn_gov_budgets_39 for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()));
drop policy if exists "39 own allocations private" on public.tn_gov_budget_allocations_39;
create policy "39 own allocations private" on public.tn_gov_budget_allocations_39 for select to authenticated using (voter_user_id=(select auth.uid()) or (select public.crowrules_is_admin()));
drop policy if exists "39 cast allocation" on public.tn_gov_budget_allocations_39;
create policy "39 cast allocation" on public.tn_gov_budget_allocations_39 for insert to authenticated with check (
 voter_user_id=(select auth.uid()) and exists(select 1 from public.tn_gov_budgets_39 b where b.id=budget_id and b.budget_status='voting' and (b.opens_at is null or b.opens_at<=now()) and (b.closes_at is null or b.closes_at>=now()))
 and exists(select 1 from public.tn_gov_proposals_39 p where p.id=proposal_id and p.proposal_status='open_for_voting')
 and (select coalesce(sum(a.allocated_amount),0) from public.tn_gov_budget_allocations_39 a where a.budget_id=budget_id and a.voter_user_id=(select auth.uid())) + allocated_amount
 <= (select b.per_member_limit from public.tn_gov_budgets_39 b where b.id=budget_id)
);
drop policy if exists "39 admins manage allocations" on public.tn_gov_budget_allocations_39;
create policy "39 admins manage allocations" on public.tn_gov_budget_allocations_39 for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()));
drop policy if exists "39 public published outcomes" on public.tn_gov_budget_outcomes_39;
create policy "39 public published outcomes" on public.tn_gov_budget_outcomes_39 for select to anon,authenticated using (true);
drop policy if exists "39 admins manage outcomes" on public.tn_gov_budget_outcomes_39;
create policy "39 admins manage outcomes" on public.tn_gov_budget_outcomes_39 for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()));
grant select on public.tn_gov_consultations_39,public.tn_gov_proposals_39,public.tn_gov_budgets_39,public.tn_gov_budget_outcomes_39 to anon,authenticated;
grant select,insert on public.tn_gov_consultation_responses_39,public.tn_gov_budget_allocations_39 to authenticated;
grant insert (respondent_user_id,consultation_id,answers) on public.tn_gov_consultation_responses_39 to authenticated;
grant insert (voter_user_id,budget_id,proposal_id,allocated_amount) on public.tn_gov_budget_allocations_39 to authenticated;
grant insert (proposer_user_id,title,category,problem_statement,proposed_action,expected_impact,estimated_cost) on public.tn_gov_proposals_39 to authenticated;

grant insert,update,delete on public.tn_gov_consultations_39,public.tn_gov_proposals_39,public.tn_gov_budgets_39,public.tn_gov_budget_outcomes_39 to authenticated;
