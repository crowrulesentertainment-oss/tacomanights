alter table public.tn_partner_organizations
 add column if not exists spotlight_published boolean not null default false,
 add column if not exists spotlight_title text,
 add column if not exists spotlight_summary text,
 add column if not exists spotlight_until timestamptz;
create table if not exists public.tn_partner_public_events (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 title text not null check(length(btrim(title)) between 3 and 180), description text not null default '',
 starts_at timestamptz not null, ends_at timestamptz, venue_name text, venue_address text,
 registration_url text check(registration_url is null or registration_url ~ '^https://'),
 status text not null default 'submitted' check(status in ('submitted','reviewing','published','declined','cancelled')),
 submitted_by uuid not null references auth.users(id), reviewed_by uuid references auth.users(id), reviewed_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(), check(ends_at is null or ends_at>starts_at));
create table if not exists public.tn_partner_audience_questions (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 broadcast_request_id uuid references public.tn_partner_broadcast_requests(id) on delete set null,
 user_id uuid not null references auth.users(id) on delete cascade, display_name text not null check(length(btrim(display_name)) between 1 and 100),
 question text not null check(length(btrim(question)) between 8 and 1200),
 status text not null default 'pending' check(status in ('pending','approved','rejected','answered','hidden')),
 producer_note text, answer_summary text, answered_at timestamptz, created_at timestamptz not null default now(),
 reviewed_by uuid references auth.users(id), reviewed_at timestamptz);
create table if not exists public.tn_partner_public_polls (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 broadcast_request_id uuid references public.tn_partner_broadcast_requests(id) on delete set null,
 title text not null check(length(btrim(title)) between 5 and 180), description text not null default '',
 options jsonb not null check(jsonb_typeof(options)='array' and jsonb_array_length(options) between 2 and 8),
 starts_at timestamptz not null default now(), ends_at timestamptz not null,
 status text not null default 'draft' check(status in ('draft','published','closed','archived')),
 results_public boolean not null default true, created_by uuid not null references auth.users(id), reviewed_by uuid references auth.users(id),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(), check(ends_at>starts_at));
create table if not exists public.tn_partner_public_poll_votes (
 id uuid primary key default gen_random_uuid(), poll_id uuid not null references public.tn_partner_public_polls(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade, option_index integer not null check(option_index between 0 and 7),
 created_at timestamptz not null default now(), unique(poll_id,user_id));
create table if not exists public.tn_partner_public_poll_totals (
 poll_id uuid not null references public.tn_partner_public_polls(id) on delete cascade,
 option_index integer not null check(option_index between 0 and 7), vote_count bigint not null default 0 check(vote_count>=0),
 primary key(poll_id,option_index));
create table if not exists public.tn_partner_impact_reports (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 period_start date not null, period_end date not null, report_title text not null, summary text not null default '',
 metrics jsonb not null default '{}'::jsonb, status text not null default 'draft' check(status in ('draft','published','archived')),
 prepared_by uuid references auth.users(id), published_at timestamptz, created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(), check(period_end>=period_start));
alter table public.tn_partner_public_events enable row level security;
alter table public.tn_partner_audience_questions enable row level security;
alter table public.tn_partner_public_polls enable row level security;
alter table public.tn_partner_public_poll_votes enable row level security;
alter table public.tn_partner_public_poll_totals enable row level security;
alter table public.tn_partner_impact_reports enable row level security;
grant select on public.tn_partner_public_events,public.tn_partner_audience_questions,public.tn_partner_public_polls,public.tn_partner_public_poll_totals to anon,authenticated;
grant insert on public.tn_partner_public_events,public.tn_partner_audience_questions,public.tn_partner_public_poll_votes to authenticated;
grant select on public.tn_partner_public_poll_votes,public.tn_partner_impact_reports to authenticated;
create policy tn_partner_public_events_public_read on public.tn_partner_public_events for select to anon,authenticated using(status='published' and exists(select 1 from public.tn_partner_organizations o where o.id=organization_id and o.status='approved' and o.verification_status='verified' and o.is_published));
create policy tn_partner_public_events_partner_read on public.tn_partner_public_events for select to authenticated using(exists(select 1 from public.tn_partner_members m where m.organization_id=organization_id and m.user_id=(select auth.uid()) and m.status='active') or tn_is_staff());
create policy tn_partner_public_events_partner_submit on public.tn_partner_public_events for insert to authenticated with check(submitted_by=(select auth.uid()) and status='submitted' and exists(select 1 from public.tn_partner_members m join public.tn_partner_organizations o on o.id=m.organization_id where m.organization_id=organization_id and m.user_id=(select auth.uid()) and m.status='active' and o.status='approved'));
create policy tn_partner_public_events_staff_manage on public.tn_partner_public_events for all to authenticated using(tn_is_staff()) with check(tn_is_staff());
create policy tn_partner_audience_questions_public_read on public.tn_partner_audience_questions for select to anon,authenticated using(status in ('approved','answered'));
create policy tn_partner_audience_questions_owner_read on public.tn_partner_audience_questions for select to authenticated using(user_id=(select auth.uid()) or tn_is_staff() or exists(select 1 from public.tn_partner_members m where m.organization_id=organization_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_audience_questions_staff_manage on public.tn_partner_audience_questions for all to authenticated using(tn_is_staff()) with check(tn_is_staff());
create policy tn_partner_public_polls_public_read on public.tn_partner_public_polls for select to anon,authenticated using(status='published' and exists(select 1 from public.tn_partner_organizations o where o.id=organization_id and o.status='approved' and o.verification_status='verified' and o.is_published));
create policy tn_partner_public_polls_partner_read on public.tn_partner_public_polls for select to authenticated using(exists(select 1 from public.tn_partner_members m where m.organization_id=organization_id and m.user_id=(select auth.uid()) and m.status='active') or tn_is_staff());
create policy tn_partner_public_polls_staff_manage on public.tn_partner_public_polls for all to authenticated using(tn_is_staff()) with check(tn_is_staff());
create policy tn_partner_poll_votes_owner_read on public.tn_partner_public_poll_votes for select to authenticated using(user_id=(select auth.uid()) or tn_is_staff());
create policy tn_partner_poll_votes_once on public.tn_partner_public_poll_votes for insert to authenticated with check(user_id=(select auth.uid()) and exists(select 1 from public.tn_partner_public_polls p where p.id=poll_id and p.status='published' and now() between p.starts_at and p.ends_at and option_index < jsonb_array_length(p.options)));
create policy tn_partner_poll_totals_public_read on public.tn_partner_public_poll_totals for select to anon,authenticated using(exists(select 1 from public.tn_partner_public_polls p where p.id=poll_id and p.status in ('published','closed') and p.results_public));
create policy tn_partner_impact_reports_partner_read on public.tn_partner_impact_reports for select to authenticated using((status='published' and exists(select 1 from public.tn_partner_members m where m.organization_id=organization_id and m.user_id=(select auth.uid()) and m.status='active')) or tn_is_staff());
create policy tn_partner_impact_reports_staff_manage on public.tn_partner_impact_reports for all to authenticated using(tn_is_staff()) with check(tn_is_staff());
create schema if not exists private;
create or replace function private.tn_partner_poll_vote_totals_sync() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_op='INSERT' then insert into public.tn_partner_public_poll_totals(poll_id,option_index,vote_count) values(new.poll_id,new.option_index,1) on conflict(poll_id,option_index) do update set vote_count=public.tn_partner_public_poll_totals.vote_count+1; return new;
 elsif tg_op='DELETE' then update public.tn_partner_public_poll_totals set vote_count=greatest(0,vote_count-1) where poll_id=old.poll_id and option_index=old.option_index; return old; end if; return null;
end $$;
revoke all on function private.tn_partner_poll_vote_totals_sync() from public,anon,authenticated;
drop trigger if exists tn_partner_poll_vote_totals_sync on public.tn_partner_public_poll_votes;
create trigger tn_partner_poll_vote_totals_sync after insert or delete on public.tn_partner_public_poll_votes for each row execute function private.tn_partner_poll_vote_totals_sync();