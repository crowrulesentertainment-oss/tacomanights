-- Tacoma Nights Volunteer Academy v1
-- Review-approved migration source. Apply as volunteer_academy_v1.
-- Requires existing public.is_moderator() and Supabase Auth.
-- Apply only after review and authenticated RLS/browser tests.
begin;

create table if not exists public.academy_courses (
 id uuid primary key default gen_random_uuid(),
 slug text not null unique check (slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$'),
 title text not null check (length(trim(title)) between 3 and 160),
 summary text not null default '' check (length(summary) <= 500),
 description text not null default '',
 category text not null default 'Community Service',
 difficulty text not null default 'beginner' check (difficulty in ('beginner','intermediate','advanced')),
 estimated_minutes integer not null default 30 check (estimated_minutes between 1 and 10000),
 status text not null default 'draft' check (status in ('draft','published','archived')),
 created_by uuid not null references auth.users(id) on delete restrict,
 published_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);

create table if not exists public.academy_lessons (
 id uuid primary key default gen_random_uuid(),
 course_id uuid not null references public.academy_courses(id) on delete cascade,
 title text not null check (length(trim(title)) between 2 and 160),
 content_md text not null default '',
 sort_order integer not null default 0,
 is_preview boolean not null default false,
 created_at timestamptz not null default now(),
 unique(course_id,sort_order)
);

create table if not exists public.academy_enrollments (
 id uuid primary key default gen_random_uuid(),
 course_id uuid not null references public.academy_courses(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 status text not null default 'active' check (status in ('active','completed')),
 enrolled_at timestamptz not null default now(),
 completed_at timestamptz,
 unique(course_id,user_id)
);

create table if not exists public.academy_lesson_progress (
 id uuid primary key default gen_random_uuid(),
 lesson_id uuid not null references public.academy_lessons(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 completed_at timestamptz not null default now(),
 unique(lesson_id,user_id)
);

create table if not exists public.academy_certificates (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 course_id uuid not null references public.academy_courses(id) on delete restrict,
 certificate_code text not null unique,
 issued_at timestamptz not null default now(),
 expires_at timestamptz,
 status text not null default 'active' check (status in ('active','expired','revoked')),
 issued_by uuid not null references auth.users(id) on delete restrict,
 unique(user_id,course_id)
);

create table if not exists public.academy_certificate_renewal_requests (
 id uuid primary key default gen_random_uuid(),
 certificate_id uuid not null references public.academy_certificates(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 reason text not null check (length(trim(reason)) between 10 and 2000),
 status text not null default 'pending' check (status in ('pending','approved','declined')),
 requested_at timestamptz not null default now(),
 reviewed_at timestamptz,
 reviewed_by uuid references auth.users(id) on delete set null
);

create table if not exists public.academy_mentor_profiles (
 user_id uuid primary key references auth.users(id) on delete cascade,
 headline text not null default '' check (length(headline) <= 160),
 bio text not null default '' check (length(bio) <= 3000),
 expertise text[] not null default '{}',
 availability text not null default 'By arrangement' check (length(availability) <= 160),
 is_active boolean not null default false,
 updated_at timestamptz not null default now()
);

create table if not exists public.academy_mentorship_requests (
 id uuid primary key default gen_random_uuid(),
 mentee_user_id uuid not null references auth.users(id) on delete cascade,
 mentor_user_id uuid not null references auth.users(id) on delete cascade,
 goals text not null check (length(trim(goals)) between 10 and 2000),
 status text not null default 'pending' check (status in ('pending','accepted','declined','cancelled')),
 requested_at timestamptz not null default now(),
 responded_at timestamptz,
 check (mentee_user_id <> mentor_user_id)
);

create table if not exists public.academy_leadership_positions (
 id uuid primary key default gen_random_uuid(),
 slug text not null unique,
 title text not null check (length(trim(title)) between 3 and 160),
 description text not null default '',
 requirements text not null default '',
 service_area text not null default 'Tacoma & Pierce County',
 status text not null default 'draft' check (status in ('draft','open','closed')),
 created_by uuid not null references auth.users(id) on delete restrict,
 created_at timestamptz not null default now()
);

create table if not exists public.academy_leadership_applications (
 id uuid primary key default gen_random_uuid(),
 position_id uuid not null references public.academy_leadership_positions(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 motivation text not null check (length(trim(motivation)) between 20 and 3000),
 experience text not null default '',
 status text not null default 'submitted' check (status in ('submitted','reviewing','accepted','declined','withdrawn')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique(position_id,user_id)
);

create index if not exists academy_lessons_course_order_idx on public.academy_lessons(course_id,sort_order);
create index if not exists academy_enrollments_user_idx on public.academy_enrollments(user_id,status);
create index if not exists academy_progress_user_idx on public.academy_lesson_progress(user_id,lesson_id);
create index if not exists academy_certificates_user_idx on public.academy_certificates(user_id,status);
create index if not exists academy_renewals_user_idx on public.academy_certificate_renewal_requests(user_id,status);
create index if not exists academy_mentors_active_idx on public.academy_mentor_profiles(is_active);
create index if not exists academy_mentorship_mentor_idx on public.academy_mentorship_requests(mentor_user_id,status);
create index if not exists academy_leadership_positions_status_idx on public.academy_leadership_positions(status);
create index if not exists academy_leadership_applications_user_idx on public.academy_leadership_applications(user_id,status);

alter table public.academy_courses enable row level security;
alter table public.academy_lessons enable row level security;
alter table public.academy_enrollments enable row level security;
alter table public.academy_lesson_progress enable row level security;
alter table public.academy_certificates enable row level security;
alter table public.academy_certificate_renewal_requests enable row level security;
alter table public.academy_mentor_profiles enable row level security;
alter table public.academy_mentorship_requests enable row level security;
alter table public.academy_leadership_positions enable row level security;
alter table public.academy_leadership_applications enable row level security;

-- Explicit Data API privileges: grants and RLS are separate security layers.
revoke all on public.academy_courses,public.academy_lessons,public.academy_enrollments,public.academy_lesson_progress,public.academy_certificates,public.academy_certificate_renewal_requests,public.academy_mentor_profiles,public.academy_mentorship_requests,public.academy_leadership_positions,public.academy_leadership_applications from anon,authenticated;
grant select on public.academy_courses,public.academy_lessons,public.academy_leadership_positions to anon;
grant select,insert,update,delete on public.academy_courses,public.academy_lessons,public.academy_enrollments,public.academy_lesson_progress,public.academy_certificates,public.academy_leadership_positions to authenticated;
grant select,insert on public.academy_certificate_renewal_requests to authenticated;
grant select,insert on public.academy_leadership_applications to authenticated;
grant update(status,updated_at) on public.academy_leadership_applications to authenticated;
grant select,insert,delete on public.academy_mentor_profiles to authenticated;
grant update(headline,bio,expertise,availability,updated_at,is_active) on public.academy_mentor_profiles to authenticated;
grant select,insert on public.academy_mentorship_requests to authenticated;
grant update(status,responded_at) on public.academy_mentorship_requests to authenticated;
grant update(status,reviewed_at,reviewed_by) on public.academy_certificate_renewal_requests to authenticated;

create policy academy_courses_public_read on public.academy_courses for select to anon using (status='published');
create policy academy_courses_member_read on public.academy_courses for select to authenticated using (status='published' or (select public.is_moderator()));
create policy academy_courses_moderator_insert on public.academy_courses for insert to authenticated with check ((select auth.uid())=created_by and (select public.is_moderator()));
create policy academy_courses_moderator_update on public.academy_courses for update to authenticated using ((select public.is_moderator())) with check ((select public.is_moderator()));

create policy academy_lessons_preview_anon on public.academy_lessons for select to anon using (is_preview and exists(select 1 from public.academy_courses c where c.id=course_id and c.status='published'));
create policy academy_lessons_member_read on public.academy_lessons for select to authenticated using (
 exists(select 1 from public.academy_courses c where c.id=course_id and c.status='published')
 and (is_preview or exists(select 1 from public.academy_enrollments e where e.course_id=academy_lessons.course_id and e.user_id=(select auth.uid())))
 or (select public.is_moderator())
);
create policy academy_lessons_moderator_insert on public.academy_lessons for insert to authenticated with check ((select public.is_moderator()));
create policy academy_lessons_moderator_update on public.academy_lessons for update to authenticated using ((select public.is_moderator())) with check ((select public.is_moderator()));
create policy academy_lessons_moderator_delete on public.academy_lessons for delete to authenticated using ((select public.is_moderator()));

create policy academy_enrollments_own_read on public.academy_enrollments for select to authenticated using (user_id=(select auth.uid()) or (select public.is_moderator()));
create policy academy_enrollments_own_insert on public.academy_enrollments for insert to authenticated with check (
 user_id=(select auth.uid()) and status='active'
 and exists(select 1 from public.academy_courses c where c.id=course_id and c.status='published')
);
create policy academy_enrollments_own_delete on public.academy_enrollments for delete to authenticated using (user_id=(select auth.uid()) and status='active');

create policy academy_progress_own_read on public.academy_lesson_progress for select to authenticated using (user_id=(select auth.uid()) or (select public.is_moderator()));
create policy academy_progress_own_insert on public.academy_lesson_progress for insert to authenticated with check (
 user_id=(select auth.uid()) and exists(
  select 1 from public.academy_lessons l join public.academy_enrollments e on e.course_id=l.course_id
  where l.id=lesson_id and e.user_id=(select auth.uid()) and e.status='active'
 )
);
create policy academy_progress_own_delete on public.academy_lesson_progress for delete to authenticated using (user_id=(select auth.uid()));

create policy academy_certificates_own_read on public.academy_certificates for select to authenticated using (user_id=(select auth.uid()) or (select public.is_moderator()));
create policy academy_certificates_moderator_insert on public.academy_certificates for insert to authenticated with check (
 (select public.is_moderator())
 and issued_by=(select auth.uid())
 and exists(select 1 from public.academy_enrollments e where e.course_id=academy_certificates.course_id and e.user_id=academy_certificates.user_id and e.status='active')
 and exists(select 1 from public.academy_lessons l where l.course_id=academy_certificates.course_id)
 and not exists(
  select 1 from public.academy_lessons l
  where l.course_id=academy_certificates.course_id
  and not exists(select 1 from public.academy_lesson_progress p where p.lesson_id=l.id and p.user_id=academy_certificates.user_id)
 )
);
create policy academy_certificates_moderator_update on public.academy_certificates for update to authenticated using ((select public.is_moderator())) with check ((select public.is_moderator()));

create policy academy_renewals_own_read on public.academy_certificate_renewal_requests for select to authenticated using (user_id=(select auth.uid()) or (select public.is_moderator()));
create policy academy_renewals_own_insert on public.academy_certificate_renewal_requests for insert to authenticated with check (
 user_id=(select auth.uid()) and status='pending'
 and exists(select 1 from public.academy_certificates c where c.id=certificate_id and c.user_id=(select auth.uid()) and c.status='active')
);
create policy academy_renewals_moderator_update on public.academy_certificate_renewal_requests for update to authenticated using ((select public.is_moderator())) with check ((select public.is_moderator()));

create policy academy_mentor_directory_read on public.academy_mentor_profiles for select to authenticated using (is_active or user_id=(select auth.uid()) or (select public.is_moderator()));
create policy academy_mentor_self_insert on public.academy_mentor_profiles for insert to authenticated with check (user_id=(select auth.uid()) and is_active=false);
create policy academy_mentor_self_update on public.academy_mentor_profiles for update to authenticated using (user_id=(select auth.uid())) with check (user_id=(select auth.uid()) and is_active=false);
create policy academy_mentor_moderator_update on public.academy_mentor_profiles for update to authenticated using ((select public.is_moderator())) with check ((select public.is_moderator()));

create policy academy_mentorship_request_read on public.academy_mentorship_requests for select to authenticated using (mentee_user_id=(select auth.uid()) or mentor_user_id=(select auth.uid()) or (select public.is_moderator()));
create policy academy_mentorship_request_insert on public.academy_mentorship_requests for insert to authenticated with check (
 mentee_user_id=(select auth.uid()) and status='pending'
 and exists(select 1 from public.academy_mentor_profiles m where m.user_id=mentor_user_id and m.is_active)
);
create policy academy_mentorship_mentor_update on public.academy_mentorship_requests for update to authenticated using (mentor_user_id=(select auth.uid()) and status='pending') with check (mentor_user_id=(select auth.uid()) and status in ('accepted','declined'));
create policy academy_mentorship_request_cancel on public.academy_mentorship_requests for update to authenticated using (mentee_user_id=(select auth.uid()) and status='pending') with check (mentee_user_id=(select auth.uid()) and status='cancelled');

create policy academy_positions_public_read on public.academy_leadership_positions for select to anon using (status='open');
create policy academy_positions_member_read on public.academy_leadership_positions for select to authenticated using (status='open' or (select public.is_moderator()));
create policy academy_positions_moderator_insert on public.academy_leadership_positions for insert to authenticated with check ((select public.is_moderator()) and created_by=(select auth.uid()));
create policy academy_positions_moderator_update on public.academy_leadership_positions for update to authenticated using ((select public.is_moderator())) with check ((select public.is_moderator()));

create policy academy_applications_own_read on public.academy_leadership_applications for select to authenticated using (user_id=(select auth.uid()) or (select public.is_moderator()));
create policy academy_applications_own_insert on public.academy_leadership_applications for insert to authenticated with check (
 user_id=(select auth.uid()) and status='submitted'
 and exists(select 1 from public.academy_leadership_positions p where p.id=position_id and p.status='open')
);
create policy academy_applications_own_withdraw on public.academy_leadership_applications for update to authenticated using (user_id=(select auth.uid()) and status in ('submitted','reviewing')) with check (user_id=(select auth.uid()) and status='withdrawn');
create policy academy_applications_moderator_update on public.academy_leadership_applications for update to authenticated using ((select public.is_moderator())) with check ((select public.is_moderator()));

commit;
