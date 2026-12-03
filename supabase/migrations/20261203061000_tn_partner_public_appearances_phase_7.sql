create table if not exists public.tn_partner_public_appearances (
 id uuid primary key default gen_random_uuid(), broadcast_request_id uuid not null unique references public.tn_partner_broadcast_requests(id) on delete cascade,
 organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade, title text not null, participant_name text not null,
 summary text not null default '', scheduled_at timestamptz not null, status text not null default 'draft' check(status in ('draft','published','completed','hidden')),
 created_by uuid references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now());
alter table public.tn_partner_audience_questions add column if not exists appearance_id uuid references public.tn_partner_public_appearances(id) on delete set null;
alter table public.tn_partner_audience_questions alter column broadcast_request_id drop not null;
alter table public.tn_partner_audience_questions add constraint tn_partner_audience_questions_appearance_required check(appearance_id is not null or broadcast_request_id is not null);
alter table public.tn_partner_public_appearances enable row level security;
grant select on public.tn_partner_public_appearances to anon,authenticated;
create policy tn_partner_public_appearances_public_read on public.tn_partner_public_appearances for select to anon,authenticated using(status in ('published','completed') and exists(select 1 from public.tn_partner_organizations o where o.id=organization_id and o.status='approved' and o.verification_status='verified' and o.is_published));
create policy tn_partner_public_appearances_partner_read on public.tn_partner_public_appearances for select to authenticated using(exists(select 1 from public.tn_partner_members m where m.organization_id=organization_id and m.user_id=(select auth.uid()) and m.status='active') or tn_is_staff());
create policy tn_partner_public_appearances_staff_manage on public.tn_partner_public_appearances for all to authenticated using(tn_is_staff()) with check(tn_is_staff());
create policy tn_partner_audience_questions_owner_submit on public.tn_partner_audience_questions for insert to authenticated with check(user_id=(select auth.uid()) and status='pending' and exists(select 1 from public.tn_partner_public_appearances a join public.tn_partner_organizations o on o.id=a.organization_id where a.id=appearance_id and a.organization_id=tn_partner_audience_questions.organization_id and a.status in ('published','completed') and o.status='approved' and o.is_published));