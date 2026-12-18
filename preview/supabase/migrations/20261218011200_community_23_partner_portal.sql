-- Community 23.0 partner portal tables and baseline RLS
create table if not exists public.tn_partner_volunteer_opportunities (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 initiative_id uuid references public.tn_partner_joint_initiatives(id) on delete set null,
 title text not null check(char_length(btrim(title)) between 4 and 140),
 description text not null check(char_length(btrim(description)) between 10 and 4000),
 skills text[] not null default '{}', location text, starts_at timestamptz, ends_at timestamptz,
 capacity integer check(capacity is null or capacity between 1 and 10000),
 status text not null default 'draft' check(status in ('draft','published','closed')),
 created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 check(ends_at is null or starts_at is null or ends_at>starts_at)
);
create index if not exists tn_partner_volunteer_opportunities_public_idx on public.tn_partner_volunteer_opportunities(status,starts_at);
create table if not exists public.tn_partner_volunteer_applications (
 id uuid primary key default gen_random_uuid(), opportunity_id uuid not null references public.tn_partner_volunteer_opportunities(id) on delete cascade,
 volunteer_user_id uuid not null references auth.users(id) on delete cascade, message text not null default '' check(char_length(message)<=1500),
 status text not null default 'applied' check(status in ('applied','accepted','declined','withdrawn')),
 reviewed_by uuid references auth.users(id), reviewed_at timestamptz, created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(), unique(opportunity_id,volunteer_user_id)
);
create index if not exists tn_partner_volunteer_applications_opportunity_idx on public.tn_partner_volunteer_applications(opportunity_id,status,created_at);
create table if not exists public.tn_partner_impact_metrics (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 initiative_id uuid references public.tn_partner_joint_initiatives(id) on delete set null,
 metric_name text not null check(char_length(btrim(metric_name)) between 2 and 100),
 metric_value numeric(14,2) not null check(metric_value>=0), metric_unit text not null check(char_length(btrim(metric_unit)) between 1 and 40),
 period_start date not null, period_end date not null, evidence_url text, notes text,
 status text not null default 'draft' check(status in ('draft','submitted','verified','rejected')),
 reported_by uuid not null references auth.users(id), reviewed_by uuid references auth.users(id), reviewed_at timestamptz, review_note text,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 check(period_end>=period_start), check(evidence_url is null or evidence_url ~* '^https?://')
);
create index if not exists tn_partner_impact_metrics_org_period_idx on public.tn_partner_impact_metrics(organization_id,period_start desc);
alter table public.tn_partner_volunteer_opportunities enable row level security;
alter table public.tn_partner_volunteer_applications enable row level security;
alter table public.tn_partner_impact_metrics enable row level security;
revoke all on public.tn_partner_volunteer_opportunities from anon,public;
revoke all on public.tn_partner_volunteer_applications from anon,public;
revoke all on public.tn_partner_impact_metrics from anon,public;
grant select on public.tn_partner_volunteer_opportunities to anon;
grant select,insert,update,delete on public.tn_partner_volunteer_opportunities to authenticated;
grant select,insert,update on public.tn_partner_volunteer_applications to authenticated;
grant select,insert,update on public.tn_partner_impact_metrics to authenticated;
create policy "partner opportunities public published read" on public.tn_partner_volunteer_opportunities for select to anon,authenticated using(status='published');
create policy "partner opportunities member read own org" on public.tn_partner_volunteer_opportunities for select to authenticated using(exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_volunteer_opportunities.organization_id and m.user_id=(select auth.uid()) and m.status='active') or tn_is_staff());
create policy "partner opportunities managers create" on public.tn_partner_volunteer_opportunities for insert to authenticated with check(created_by=(select auth.uid()) and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_volunteer_opportunities.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager')));
create policy "partner opportunities managers update" on public.tn_partner_volunteer_opportunities for update to authenticated using(exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_volunteer_opportunities.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager')) or tn_is_staff()) with check(exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_volunteer_opportunities.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager')) or tn_is_staff());
create policy "partner opportunities managers delete" on public.tn_partner_volunteer_opportunities for delete to authenticated using(exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_volunteer_opportunities.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager')) or tn_is_staff());
create policy "partner volunteer applicant read own" on public.tn_partner_volunteer_applications for select to authenticated using(volunteer_user_id=(select auth.uid()) or tn_is_staff() or exists(select 1 from public.tn_partner_volunteer_opportunities o join public.tn_partner_members m on m.organization_id=o.organization_id where o.id=tn_partner_volunteer_applications.opportunity_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager')));
create policy "partner volunteer applicant create own" on public.tn_partner_volunteer_applications for insert to authenticated with check(volunteer_user_id=(select auth.uid()) and status='applied' and exists(select 1 from public.tn_partner_volunteer_opportunities o where o.id=opportunity_id and o.status='published'));
create policy "partner volunteer applicant withdraw own" on public.tn_partner_volunteer_applications for update to authenticated using(volunteer_user_id=(select auth.uid()) and status='applied') with check(volunteer_user_id=(select auth.uid()) and status='withdrawn');
create policy "partner volunteer managers review" on public.tn_partner_volunteer_applications for update to authenticated using(exists(select 1 from public.tn_partner_volunteer_opportunities o join public.tn_partner_members m on m.organization_id=o.organization_id where o.id=tn_partner_volunteer_applications.opportunity_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager')) or tn_is_staff()) with check(status in ('accepted','declined','withdrawn') and (reviewed_by=(select auth.uid()) or status='withdrawn'));
create policy "partner impact metrics member read" on public.tn_partner_impact_metrics for select to authenticated using(exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_impact_metrics.organization_id and m.user_id=(select auth.uid()) and m.status='active') or tn_is_staff());
create policy "partner impact metrics member create" on public.tn_partner_impact_metrics for insert to authenticated with check(reported_by=(select auth.uid()) and status in ('draft','submitted') and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_impact_metrics.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager')));
create policy "partner impact metrics member update draft" on public.tn_partner_impact_metrics for update to authenticated using(reported_by=(select auth.uid()) and status in ('draft','rejected') and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_impact_metrics.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager'))) with check(reported_by=(select auth.uid()) and status in ('draft','submitted','rejected'));
create policy "partner impact metrics staff review" on public.tn_partner_impact_metrics for update to authenticated using(tn_is_staff()) with check(tn_is_staff());