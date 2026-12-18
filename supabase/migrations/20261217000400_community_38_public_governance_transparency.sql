-- Community 38.0 — Public Governance Transparency & Impact Reporting
-- Public read access is restricted to explicitly published records. Confidential
-- ballots, private disclosures, and internal audit rows are not exposed here.
create table if not exists public.tn_gov_resolutions_38 (
 id uuid primary key default gen_random_uuid(),
 motion_id uuid references public.tn_gov_motions_37(id) on delete set null,
 resolution_number text not null unique,
 title text not null check(length(trim(title)) between 3 and 180),
 public_summary text not null default '',
 resolution_text text not null default '',
 adopted_at date,
 resolution_status text not null default 'draft' check(resolution_status in ('draft','published','archived')),
 published_at timestamptz, published_by uuid references auth.users(id),
 created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.tn_gov_annual_reports_38 (
 id uuid primary key default gen_random_uuid(),
 report_year integer not null check(report_year between 2000 and 2200),
 title text not null check(length(trim(title)) between 3 and 180),
 executive_summary text not null default '',
 report_body text not null default '',
 methodology text not null default '',
 metrics jsonb not null default '{}'::jsonb check(jsonb_typeof(metrics)='object'),
 report_status text not null default 'draft' check(report_status in ('draft','review','published','archived')),
 published_at timestamptz, published_by uuid references auth.users(id),
 created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index if not exists tn_gov38_annual_reports_year_idx on public.tn_gov_annual_reports_38(report_year desc,report_status);
create table if not exists public.tn_gov_scorecards_38 (
 id uuid primary key default gen_random_uuid(),
 period_label text not null check(length(trim(period_label)) between 2 and 100),
 period_start date, period_end date,
 title text not null check(length(trim(title)) between 3 and 180),
 summary text not null default '',
 metrics jsonb not null default '{}'::jsonb check(jsonb_typeof(metrics)='object'),
 methodology text not null default '',
 scorecard_status text not null default 'draft' check(scorecard_status in ('draft','published','archived')),
 published_at timestamptz, published_by uuid references auth.users(id),
 created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 check(period_end is null or period_start is null or period_end>=period_start)
);
create index if not exists tn_gov38_scorecards_period_idx on public.tn_gov_scorecards_38(period_start desc,scorecard_status);
create table if not exists public.tn_gov_oversight_38 (
 id uuid primary key default gen_random_uuid(),
 reference_code text not null unique default ('OVS-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10))),
 submitter_user_id uuid not null references auth.users(id) on delete cascade,
 category text not null check(category in ('resolution','public-report','service-delivery','volunteer-experience','policy','other')),
 subject text not null check(length(trim(subject)) between 3 and 160),
 details text not null check(length(trim(details)) between 10 and 5000),
 oversight_status text not null default 'submitted' check(oversight_status in ('submitted','reviewing','answered','closed')),
 public_response text not null default '',
 is_public boolean not null default false,
 response_published_at timestamptz,
 reviewed_by uuid references auth.users(id), reviewed_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index if not exists tn_gov38_oversight_user_idx on public.tn_gov_oversight_38(submitter_user_id,created_at desc);
create index if not exists tn_gov38_oversight_status_idx on public.tn_gov_oversight_38(oversight_status,created_at desc);
create table if not exists public.tn_gov_oversight_public_responses_38 (
 id uuid primary key references public.tn_gov_oversight_38(id) on delete cascade,
 reference_code text not null,
 category text not null,
 subject text not null,
 public_response text not null,
 published_at timestamptz not null default now(),
 published_by uuid references auth.users(id)
);
create table if not exists public.tn_gov_public_updates_38 (
 id uuid primary key default gen_random_uuid(),
 update_type text not null check(update_type in ('council','resolution','report','accountability','community')),
 title text not null check(length(trim(title)) between 3 and 180),
 summary text not null default '',
 source_url text,
 update_status text not null default 'draft' check(update_status in ('draft','published','archived')),
 published_at timestamptz,
 created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 check(source_url is null or source_url ~ '^https://')
);
create index if not exists tn_gov38_updates_published_idx on public.tn_gov_public_updates_38(published_at desc) where update_status='published';

do $gov$
declare t text;
begin
 foreach t in array array['tn_gov_resolutions_38','tn_gov_annual_reports_38','tn_gov_scorecards_38','tn_gov_oversight_38','tn_gov_oversight_public_responses_38','tn_gov_public_updates_38'] loop
  execute format('alter table public.%I enable row level security',t);
  execute format('grant select on public.%I to anon,authenticated',t);
  execute format('grant insert,update,delete on public.%I to authenticated',t);
 end loop;
end $gov$;

drop policy if exists "Public published resolutions" on public.tn_gov_resolutions_38;
create policy "Public published resolutions" on public.tn_gov_resolutions_38 for select to anon using(resolution_status='published');
drop policy if exists "Members published resolutions" on public.tn_gov_resolutions_38;
create policy "Members published resolutions" on public.tn_gov_resolutions_38 for select to authenticated using(resolution_status='published' or (select crowrules_is_admin()));
drop policy if exists "Admins manage resolutions" on public.tn_gov_resolutions_38;
create policy "Admins manage resolutions" on public.tn_gov_resolutions_38 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));

drop policy if exists "Public published annual reports" on public.tn_gov_annual_reports_38;
create policy "Public published annual reports" on public.tn_gov_annual_reports_38 for select to anon using(report_status='published');
drop policy if exists "Members published annual reports" on public.tn_gov_annual_reports_38;
create policy "Members published annual reports" on public.tn_gov_annual_reports_38 for select to authenticated using(report_status='published' or (select crowrules_is_admin()));
drop policy if exists "Admins manage annual reports" on public.tn_gov_annual_reports_38;
create policy "Admins manage annual reports" on public.tn_gov_annual_reports_38 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));

drop policy if exists "Public published scorecards" on public.tn_gov_scorecards_38;
create policy "Public published scorecards" on public.tn_gov_scorecards_38 for select to anon using(scorecard_status='published');
drop policy if exists "Members published scorecards" on public.tn_gov_scorecards_38;
create policy "Members published scorecards" on public.tn_gov_scorecards_38 for select to authenticated using(scorecard_status='published' or (select crowrules_is_admin()));
drop policy if exists "Admins manage scorecards" on public.tn_gov_scorecards_38;
create policy "Admins manage scorecards" on public.tn_gov_scorecards_38 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));

drop policy if exists "Submitter or admin can read oversight" on public.tn_gov_oversight_38;
create policy "Submitter or admin can read oversight" on public.tn_gov_oversight_38 for select to authenticated using(submitter_user_id=(select auth.uid()) or (select crowrules_is_admin()));
drop policy if exists "Public can read answered oversight" on public.tn_gov_oversight_38;
revoke select on public.tn_gov_oversight_38 from anon;
drop policy if exists "Public can read published oversight responses" on public.tn_gov_oversight_public_responses_38;
create policy "Public can read published oversight responses" on public.tn_gov_oversight_public_responses_38 for select to anon,authenticated using(true);
drop policy if exists "Admins manage published oversight responses" on public.tn_gov_oversight_public_responses_38;
create policy "Admins manage published oversight responses" on public.tn_gov_oversight_public_responses_38 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));
drop policy if exists "Members submit oversight" on public.tn_gov_oversight_38;
create policy "Members submit oversight" on public.tn_gov_oversight_38 for insert to authenticated with check(submitter_user_id=(select auth.uid()) and oversight_status='submitted' and is_public=false and public_response='');
drop policy if exists "Admins review oversight" on public.tn_gov_oversight_38;
create policy "Admins review oversight" on public.tn_gov_oversight_38 for update to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));
revoke update on public.tn_gov_oversight_38 from authenticated;
grant update(oversight_status,public_response,is_public,response_published_at,reviewed_by,reviewed_at) on public.tn_gov_oversight_38 to authenticated;
revoke insert on public.tn_gov_oversight_38 from authenticated;
grant insert(submitter_user_id,category,subject,details) on public.tn_gov_oversight_38 to authenticated;

drop policy if exists "Public published updates" on public.tn_gov_public_updates_38;
create policy "Public published updates" on public.tn_gov_public_updates_38 for select to anon using(update_status='published');
drop policy if exists "Members published updates" on public.tn_gov_public_updates_38;
create policy "Members published updates" on public.tn_gov_public_updates_38 for select to authenticated using(update_status='published' or (select crowrules_is_admin()));
drop policy if exists "Admins manage public updates" on public.tn_gov_public_updates_38;
create policy "Admins manage public updates" on public.tn_gov_public_updates_38 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));

