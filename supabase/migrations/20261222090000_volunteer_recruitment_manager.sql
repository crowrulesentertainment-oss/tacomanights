-- Volunteer Recruitment Manager: public intake with staff-only review.
create table if not exists public.tn_volunteer_recruitment_requests (
 id uuid primary key default gen_random_uuid(),
 contact_name text not null check(char_length(btrim(contact_name)) between 2 and 120),
 organization_name text not null check(char_length(btrim(organization_name)) between 2 and 180),
 contact_email text not null check(contact_email ~* '^[^[:space:]@]+@[^[:space:]@]+\\.[^[:space:]@]+$'),
 phone text not null default '' check(char_length(phone)<=50),
 request_type text not null check(request_type in ('Event volunteer recruitment','Ongoing volunteer opportunity','One-day community project','Business or employee volunteer team','Community partnership inquiry')),
 location text not null check(char_length(btrim(location)) between 2 and 220),
 event_date date,
 volunteers_needed integer check(volunteers_needed is null or volunteers_needed between 1 and 10000),
 roles_needed text not null check(char_length(btrim(roles_needed)) between 3 and 1200),
 details text not null default '' check(char_length(details)<=2500),
 consent boolean not null default false check(consent),
 status text not null default 'received' check(status in ('received','reviewing','approved','recruiting','staffed','completed','declined')),
 volunteers_confirmed integer not null default 0 check(volunteers_confirmed between 0 and 10000),
 assigned_to uuid references auth.users(id) on delete set null,
 coordinator_notes text not null default '' check(char_length(coordinator_notes)<=2500),
 reviewed_by uuid references auth.users(id) on delete set null,
 reviewed_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 check(volunteers_needed is null or volunteers_confirmed<=10000)
);
create index if not exists tn_volunteer_recruitment_status_date_idx on public.tn_volunteer_recruitment_requests(status,event_date,created_at desc);
create index if not exists tn_volunteer_recruitment_created_idx on public.tn_volunteer_recruitment_requests(created_at desc);
alter table public.tn_volunteer_recruitment_requests enable row level security;
revoke all on public.tn_volunteer_recruitment_requests from public,anon;
grant insert(contact_name,organization_name,contact_email,phone,request_type,location,event_date,volunteers_needed,roles_needed,details,consent) on public.tn_volunteer_recruitment_requests to anon,authenticated;
grant select,update on public.tn_volunteer_recruitment_requests to authenticated;
drop policy if exists "Public can submit volunteer recruitment requests" on public.tn_volunteer_recruitment_requests;
create policy "Public can submit volunteer recruitment requests" on public.tn_volunteer_recruitment_requests
 for insert to anon,authenticated with check (
  consent is true and status='received' and volunteers_confirmed=0 and assigned_to is null
  and coordinator_notes='' and reviewed_by is null and reviewed_at is null
 );
drop policy if exists "Mission Control staff read volunteer recruitment requests" on public.tn_volunteer_recruitment_requests;
create policy "Mission Control staff read volunteer recruitment requests" on public.tn_volunteer_recruitment_requests
 for select to authenticated using (public.tn_is_staff());
drop policy if exists "Mission Control staff manage volunteer recruitment requests" on public.tn_volunteer_recruitment_requests;
create policy "Mission Control staff manage volunteer recruitment requests" on public.tn_volunteer_recruitment_requests
 for update to authenticated using (public.tn_is_staff()) with check (public.tn_is_staff());
