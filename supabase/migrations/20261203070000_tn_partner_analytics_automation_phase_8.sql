create schema if not exists private;
revoke all on schema private from public,anon,authenticated;
create table if not exists public.tn_partner_analytics_events (
 id uuid primary key default gen_random_uuid(), event_id uuid not null unique,
 organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 target_type text not null check(target_type in ('profile','event','appearance','poll')),
 target_id uuid not null,
 event_type text not null check(event_type in ('profile_view','spotlight_view','event_view','event_registration_click','appearance_view','appearance_click','poll_view')),
 session_id uuid not null, referrer_host text not null default '',
 occurred_at timestamptz not null default now(),
 constraint tn_partner_analytics_referrer_host_check check(length(referrer_host)<=255 and referrer_host !~ '[/@?#]')
);
create index if not exists tn_partner_analytics_events_org_time_idx on public.tn_partner_analytics_events(organization_id,occurred_at desc);
create index if not exists tn_partner_analytics_events_target_time_idx on public.tn_partner_analytics_events(target_type,target_id,occurred_at desc);
alter table public.tn_partner_analytics_events enable row level security;
revoke all on public.tn_partner_analytics_events from public,anon,authenticated;
grant insert on public.tn_partner_analytics_events to anon,authenticated;
create policy tn_partner_analytics_public_insert on public.tn_partner_analytics_events for insert to anon,authenticated with check (
(target_type='profile' and event_type='profile_view' and target_id=organization_id and exists(select 1 from public.tn_partner_organizations o where o.id=tn_partner_analytics_events.organization_id and o.status='approved' and o.verification_status='verified' and o.is_published))
or (target_type='profile' and event_type='spotlight_view' and target_id=organization_id and exists(select 1 from public.tn_partner_organizations o where o.id=tn_partner_analytics_events.organization_id and o.status='approved' and o.verification_status='verified' and o.is_published and o.spotlight_published and (o.spotlight_until is null or o.spotlight_until>now())))
or (target_type='event' and event_type in ('event_view','event_registration_click') and exists(select 1 from public.tn_partner_public_events e join public.tn_partner_organizations o on o.id=e.organization_id where e.id=tn_partner_analytics_events.target_id and e.organization_id=tn_partner_analytics_events.organization_id and e.status='published' and o.status='approved' and o.verification_status='verified' and o.is_published))
or (target_type='appearance' and event_type in ('appearance_view','appearance_click') and exists(select 1 from public.tn_partner_public_appearances a join public.tn_partner_organizations o on o.id=a.organization_id where a.id=tn_partner_analytics_events.target_id and a.organization_id=tn_partner_analytics_events.organization_id and a.status in ('published','completed') and o.status='approved' and o.verification_status='verified' and o.is_published))
or (target_type='poll' and event_type='poll_view' and exists(select 1 from public.tn_partner_public_polls p join public.tn_partner_organizations o on o.id=p.organization_id where p.id=tn_partner_analytics_events.target_id and p.organization_id=tn_partner_analytics_events.organization_id and p.status='published' and o.status='approved' and o.verification_status='verified' and o.is_published))
);
create table if not exists public.tn_partner_analytics_daily (
 organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 activity_date date not null,target_type text not null,target_id uuid not null,event_type text not null,
 referrer_host text not null default '',event_count bigint not null default 0,unique_sessions bigint not null default 0,
 updated_at timestamptz not null default now(),
 primary key(organization_id,activity_date,target_type,target_id,event_type,referrer_host)
);
create index if not exists tn_partner_analytics_daily_org_date_idx on public.tn_partner_analytics_daily(organization_id,activity_date desc);
alter table public.tn_partner_analytics_daily enable row level security;
revoke all on public.tn_partner_analytics_daily from public,anon,authenticated;
grant select on public.tn_partner_analytics_daily to authenticated;
create policy tn_partner_analytics_daily_partner_read on public.tn_partner_analytics_daily for select to authenticated using (
public.tn_is_staff() or exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_analytics_daily.organization_id and m.user_id=(select auth.uid()) and m.status='active')
);
