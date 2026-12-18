create table public.tn_gov_planning_initiatives_42(
 id uuid primary key default gen_random_uuid(),
 initiative_title text not null check(length(trim(initiative_title)) between 3 and 180),
 need_category text not null,
 area_type text not null check(area_type in('neighborhood','zip_code','city','region','multi_area')),
 area_name text not null,
 observed_need numeric not null default 0 check(observed_need>=0),
 baseline_need numeric check(baseline_need is null or baseline_need>=0),
 projected_need numeric not null default 0 check(projected_need>=0),
 unit_label text not null default 'people',
 forecast_horizon_months integer not null default 12 check(forecast_horizon_months between 1 and 60),
 confidence_level text not null default 'low' check(confidence_level in('low','medium','high')),
 urgency_score numeric not null default 0 check(urgency_score between 0 and 25),
 impact_score numeric not null default 0 check(impact_score between 0 and 25),
 readiness_score numeric not null default 0 check(readiness_score between 0 and 25),
 affordability_score numeric not null default 0 check(affordability_score between 0 and 25),
 priority_score numeric generated always as (urgency_score+impact_score+readiness_score+affordability_score) stored,
 estimated_budget numeric not null default 0 check(estimated_budget>=0),
 recommendation text not null,
 source_methodology text not null,
 key_assumptions text not null,
 planning_status text not null default 'draft' check(planning_status in('draft','published','archived')),
 reviewed_at timestamptz,
 created_by uuid not null default auth.uid(),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table public.tn_gov_planning_resources_42(
 id uuid primary key default gen_random_uuid(),
 initiative_id uuid not null references public.tn_gov_planning_initiatives_42(id) on delete cascade,
 resource_name text not null,
 resource_type text not null,
 quantity numeric not null check(quantity>=0),
 unit_label text not null,
 estimated_unit_cost numeric not null default 0 check(estimated_unit_cost>=0),
 estimated_total_cost numeric generated always as (quantity*estimated_unit_cost) stored,
 availability_notes text,
 source_methodology text not null,
 created_by uuid not null default auth.uid(),
 created_at timestamptz not null default now()
);
create table public.tn_gov_planning_scenarios_42(
 id uuid primary key default gen_random_uuid(),
 initiative_id uuid not null references public.tn_gov_planning_initiatives_42(id) on delete cascade,
 scenario_name text not null,
 scenario_type text not null check(scenario_type in('conservative','baseline','expanded')),
 demand_multiplier numeric not null default 1 check(demand_multiplier between 0 and 10),
 funding_available numeric not null default 0 check(funding_available>=0),
 projected_demand numeric not null check(projected_demand>=0),
 scenario_assumptions text not null,
 scenario_status text not null default 'published' check(scenario_status in('draft','published','archived')),
 created_by uuid not null default auth.uid(),
 created_at timestamptz not null default now()
);
create index tn_gov_plan_42_status_score_idx on public.tn_gov_planning_initiatives_42(planning_status,priority_score desc);
create index tn_gov_plan_resources_42_initiative_idx on public.tn_gov_planning_resources_42(initiative_id);
create index tn_gov_plan_scenarios_42_initiative_idx on public.tn_gov_planning_scenarios_42(initiative_id,scenario_status);
alter table public.tn_gov_planning_initiatives_42 enable row level security;
alter table public.tn_gov_planning_resources_42 enable row level security;
alter table public.tn_gov_planning_scenarios_42 enable row level security;
create policy "Public reads published planning initiatives" on public.tn_gov_planning_initiatives_42 for select to anon,authenticated using(planning_status='published' or (select public.crowrules_is_admin()));
create policy "Admins manage planning initiatives" on public.tn_gov_planning_initiatives_42 for all to authenticated using((select public.crowrules_is_admin())) with check((select public.crowrules_is_admin()));
create policy "Public reads resources for published initiatives" on public.tn_gov_planning_resources_42 for select to anon,authenticated using(exists(select 1 from public.tn_gov_planning_initiatives_42 i where i.id=initiative_id and i.planning_status='published') or (select public.crowrules_is_admin()));
create policy "Admins manage planning resources" on public.tn_gov_planning_resources_42 for all to authenticated using((select public.crowrules_is_admin())) with check((select public.crowrules_is_admin()));
create policy "Public reads published planning scenarios" on public.tn_gov_planning_scenarios_42 for select to anon,authenticated using((scenario_status='published' and exists(select 1 from public.tn_gov_planning_initiatives_42 i where i.id=initiative_id and i.planning_status='published')) or (select public.crowrules_is_admin()));
create policy "Admins manage planning scenarios" on public.tn_gov_planning_scenarios_42 for all to authenticated using((select public.crowrules_is_admin())) with check((select public.crowrules_is_admin()));
grant select on public.tn_gov_planning_initiatives_42,public.tn_gov_planning_resources_42,public.tn_gov_planning_scenarios_42 to anon,authenticated;
grant insert,update,delete on public.tn_gov_planning_initiatives_42,public.tn_gov_planning_resources_42,public.tn_gov_planning_scenarios_42 to authenticated;