-- Community 32.0: volunteer course authoring, private answer keys, assessment grading and certificate rules.
alter table public.cr_academy_courses_18 add column if not exists assessment_required boolean not null default false, add column if not exists assessment_pass_score integer not null default 80, add column if not exists certificate_enabled boolean not null default true, add column if not exists certificate_validity_months integer;
do $ begin if not exists(select 1 from pg_constraint where conname='cr18_assessment_pass_score_range') then alter table public.cr_academy_courses_18 add constraint cr18_assessment_pass_score_range check(assessment_pass_score between 1 and 100); end if; if not exists(select 1 from pg_constraint where conname='cr18_certificate_validity_range') then alter table public.cr_academy_courses_18 add constraint cr18_certificate_validity_range check(certificate_validity_months is null or certificate_validity_months between 1 and 120); end if; end $;
create table if not exists public.cr_academy_assessment_questions_18(id uuid primary key default gen_random_uuid(),course_id uuid not null references public.cr_academy_courses_18(id) on delete cascade,prompt text not null check(length(trim(prompt)) between 5 and 1200),options jsonb not null check(jsonb_typeof(options)='array' and jsonb_array_length(options) between 2 and 6),explanation text not null default '',sort_order integer not null default 0,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
alter table public.cr_academy_assessment_questions_18 drop column if exists correct_answer;
alter table public.cr_academy_certificates_18 add column if not exists expires_at timestamptz;
create table if not exists public.cr_academy_assessment_answer_keys_18(question_id uuid primary key references public.cr_academy_assessment_questions_18(id) on delete cascade,correct_answer text not null,created_at timestamptz not null default now());
create table if not exists public.cr_academy_assessment_attempts_18(id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users(id) on delete cascade,course_id uuid not null references public.cr_academy_courses_18(id) on delete cascade,answers jsonb not null default '{}'::jsonb check(jsonb_typeof(answers)='object'),score integer not null default 0 check(score between 0 and 100),passed boolean not null default false,submitted_at timestamptz not null default now());
create index if not exists cr18_assessment_questions_course_idx on public.cr_academy_assessment_questions_18(course_id,sort_order);
create index if not exists cr18_assessment_attempts_user_idx on public.cr_academy_assessment_attempts_18(user_id,course_id,submitted_at desc);
alter table public.cr_academy_assessment_questions_18 enable row level security;
alter table public.cr_academy_assessment_answer_keys_18 enable row level security;
alter table public.cr_academy_assessment_attempts_18 enable row level security;
revoke all on public.cr_academy_assessment_questions_18,public.cr_academy_assessment_answer_keys_18,public.cr_academy_assessment_attempts_18 from public,anon,authenticated;
grant select,insert,update,delete on public.cr_academy_assessment_questions_18 to authenticated;
grant select,insert,delete on public.cr_academy_assessment_answer_keys_18 to authenticated;
grant select,insert on public.cr_academy_assessment_attempts_18 to authenticated;
drop policy if exists cr18_assessment_questions_read on public.cr_academy_assessment_questions_18;
create policy cr18_assessment_questions_read on public.cr_academy_assessment_questions_18 for select to authenticated using(exists(select 1 from public.cr_academy_courses_18 c where c.id=course_id and(c.status='published' or c.creator_id=(select auth.uid()) or(select public.crowrules_is_admin()))));
drop policy if exists cr18_assessment_questions_admin_all on public.cr_academy_assessment_questions_18;
create policy cr18_assessment_questions_admin_all on public.cr_academy_assessment_questions_18 for all to authenticated using((select public.crowrules_is_admin())) with check((select public.crowrules_is_admin()));
drop policy if exists cr18_assessment_answer_keys_admin on public.cr_academy_assessment_answer_keys_18;
create policy cr18_assessment_answer_keys_admin on public.cr_academy_assessment_answer_keys_18 for all to authenticated using((select public.crowrules_is_admin())) with check((select public.crowrules_is_admin()));
drop policy if exists cr18_assessment_attempts_read on public.cr_academy_assessment_attempts_18;
create policy cr18_assessment_attempts_read on public.cr_academy_assessment_attempts_18 for select to authenticated using(user_id=(select auth.uid()) or(select public.crowrules_is_admin()));
drop policy if exists cr18_assessment_attempts_insert on public.cr_academy_assessment_attempts_18;
create policy cr18_assessment_attempts_insert on public.cr_academy_assessment_attempts_18 for insert to authenticated with check(user_id=(select auth.uid()) and exists(select 1 from public.cr_academy_enrollments_18 e join public.cr_academy_courses_18 c on c.id=e.course_id where e.user_id=(select auth.uid()) and e.course_id=public.cr_academy_assessment_attempts_18.course_id and c.status='published' and c.assessment_required=true));
drop policy if exists cr18_course_admin_all on public.cr_academy_courses_18;
create policy cr18_course_admin_all on public.cr_academy_courses_18 for all to authenticated using((select public.crowrules_is_admin())) with check((select public.crowrules_is_admin()));
drop policy if exists cr18_lesson_admin_all on public.cr_academy_lessons_18;
create policy cr18_lesson_admin_all on public.cr_academy_lessons_18 for all to authenticated using((select public.crowrules_is_admin())) with check((select public.crowrules_is_admin()));
create or replace function public.cr18_grade_volunteer_assessment() returns trigger language plpgsql security definer set search_path='' as $$
declare total_count integer; correct_count integer; pass_mark integer; published boolean;
begin
 if auth.uid() is null or auth.uid()<>new.user_id then raise exception 'Assessment user mismatch'; end if;
 select count(*),coalesce(max(c.assessment_pass_score),80),coalesce(bool_or(c.status='published'),false) into total_count,pass_mark,published from public.cr_academy_assessment_questions_18 q join public.cr_academy_courses_18 c on c.id=q.course_id where q.course_id=new.course_id;
 if not published or total_count=0 then raise exception 'Assessment is not available'; end if;
 if not exists(select 1 from public.cr_academy_enrollments_18 e where e.course_id=new.course_id and e.user_id=new.user_id) then raise exception 'Enrollment required'; end if;
 select count(*) into correct_count from public.cr_academy_assessment_questions_18 q join public.cr_academy_assessment_answer_keys_18 k on k.question_id=q.id where q.course_id=new.course_id and new.answers->>q.id::text=k.correct_answer;
 new.score:=round((correct_count::numeric/total_count::numeric)*100)::integer; new.passed:=new.score>=pass_mark; return new;
end $$;
revoke all on function public.cr18_grade_volunteer_assessment() from public,anon,authenticated;
drop trigger if exists cr18_grade_volunteer_assessment on public.cr_academy_assessment_attempts_18;
create trigger cr18_grade_volunteer_assessment before insert on public.cr_academy_assessment_attempts_18 for each row execute function public.cr18_grade_volunteer_assessment();
drop policy if exists cr18_certificate_insert on public.cr_academy_certificates_18;
create policy cr18_certificate_insert on public.cr_academy_certificates_18 for insert to authenticated with check(user_id=(select auth.uid()) and exists(select 1 from public.cr_academy_enrollments_18 e where e.user_id=(select auth.uid()) and e.course_id=public.cr_academy_certificates_18.course_id) and exists(select 1 from public.cr_academy_courses_18 c where c.id=public.cr_academy_certificates_18.course_id and c.status='published' and c.certificate_enabled=true) and (select count(*) from public.cr_academy_lessons_18 l where l.course_id=public.cr_academy_certificates_18.course_id and l.is_required)>0 and (select count(*) from public.cr_academy_lessons_18 l where l.course_id=public.cr_academy_certificates_18.course_id and l.is_required)=(select count(*) from public.cr_academy_lesson_progress_18 p join public.cr_academy_lessons_18 l on l.id=p.lesson_id where p.user_id=(select auth.uid()) and p.course_id=public.cr_academy_certificates_18.course_id and p.completed_at is not null and l.is_required) and (not exists(select 1 from public.cr_academy_courses_18 c where c.id=public.cr_academy_certificates_18.course_id and c.assessment_required=true) or exists(select 1 from public.cr_academy_assessment_attempts_18 a where a.user_id=(select auth.uid()) and a.course_id=public.cr_academy_certificates_18.course_id and a.passed=true)));

create or replace function public.cr18_set_certificate_expiry() returns trigger language plpgsql set search_path='' as $$
declare validity integer;
begin
 if auth.uid() is null or auth.uid()<>new.user_id then raise exception 'Certificate user mismatch'; end if;
 select certificate_validity_months into validity from public.cr_academy_courses_18 where id=new.course_id and status='published' and certificate_enabled=true;
 if not found then raise exception 'Certificate is not enabled for this course'; end if;
 if validity is null then new.expires_at:=null; else new.expires_at:=coalesce(new.issued_at,now())+(validity||' months')::interval; end if;
 return new;
end $$;
drop trigger if exists cr18_set_certificate_expiry on public.cr_academy_certificates_18;
create trigger cr18_set_certificate_expiry before insert on public.cr_academy_certificates_18 for each row execute function public.cr18_set_certificate_expiry();
