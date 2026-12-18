-- Community 35.0: Volunteer Career & Leadership Pathways
create table if not exists public.tn_volunteer_leadership_tracks_35 (
 id uuid primary key default gen_random_uuid(), title text not null check(length(trim(title)) between 3 and 120),
 slug text not null unique, description text not null default '', level text not null default 'emerging' check(level in ('emerging','developing','advanced')),
 competencies jsonb not null default '[]'::jsonb check(jsonb_typeof(competencies)='array'),
 course_id uuid references public.cr_academy_courses_18(id) on delete set null,
 minimum_service_hours numeric(8,2) not null default 0 check(minimum_service_hours>=0),
 is_active boolean not null default true, created_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.tn_volunteer_pathway_enrollments_35 (
 id uuid primary key default gen_random_uuid(), track_id uuid not null references public.tn_volunteer_leadership_tracks_35(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 status text not null default 'active' check(status in ('active','completed','paused','withdrawn')),
 enrolled_at timestamptz not null default now(), completed_at timestamptz, unique(track_id,user_id)
);
create table if not exists public.tn_volunteer_pathway_progress_35 (
 id uuid primary key default gen_random_uuid(), enrollment_id uuid not null references public.tn_volunteer_pathway_enrollments_35(id) on delete cascade,
 competency_key text not null, completed boolean not null default false, evidence_url text, reflection text not null default '',
 verified_by uuid references auth.users(id) on delete set null, verified_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(), unique(enrollment_id,competency_key)
);
create table if not exists public.tn_volunteer_pathway_profiles_35 (
 user_id uuid primary key references auth.users(id) on delete cascade, display_name text not null default '',
 headline text not null default '', bio text not null default '', skills text[] not null default '{}',
 interests text[] not null default '{}', mentor_opt_in boolean not null default false,
 mentor_capacity integer not null default 1 check(mentor_capacity between 1 and 10), availability text not null default '',
 updated_at timestamptz not null default now()
);
alter table public.tn_volunteer_pathway_profiles_35 add column if not exists display_name text not null default '';
create table if not exists public.tn_volunteer_mentorships_35 (
 id uuid primary key default gen_random_uuid(), mentor_user_id uuid not null references auth.users(id) on delete cascade,
 mentee_user_id uuid not null references auth.users(id) on delete cascade,
 status text not null default 'requested' check(status in ('requested','accepted','declined','completed','cancelled')),
 focus text not null default '', goals text not null default '', mentor_note text not null default '',
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 check(mentor_user_id<>mentee_user_id), unique(mentor_user_id,mentee_user_id)
);
create table if not exists public.tn_volunteer_portfolio_entries_35 (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
 title text not null check(length(trim(title)) between 3 and 140), description text not null default '',
 entry_type text not null default 'project' check(entry_type in ('project','service','qualification','achievement')),
 service_hours_id uuid references public.community_volunteer_service_hours(id) on delete set null,
 certificate_id uuid references public.cr_academy_certificates_18(id) on delete set null,
 evidence_url text, is_public boolean not null default false, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.tn_volunteer_partner_endorsements_35 (
 id uuid primary key default gen_random_uuid(), volunteer_user_id uuid not null references auth.users(id) on delete cascade,
 organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 issued_by uuid not null references auth.users(id) on delete restrict,
 competency text not null check(length(trim(competency)) between 2 and 120),
 statement text not null check(length(trim(statement)) between 10 and 1200), evidence_url text,
 is_public boolean not null default true, created_at timestamptz not null default now()
);
create or replace function public.tn_vlp35_check_mentor_capacity() returns trigger language plpgsql security invoker set search_path=public as $
declare v_capacity integer; v_active integer;
begin
 if new.status in ('requested','accepted') then
  select mentor_capacity into v_capacity from public.tn_volunteer_pathway_profiles_35 where user_id=new.mentor_user_id and mentor_opt_in=true;
  if not found then raise exception 'This volunteer is not currently accepting mentorship requests'; end if;
  if new.status='accepted' then
   select count(*) into v_active from public.tn_volunteer_mentorships_35 m where m.mentor_user_id=new.mentor_user_id and m.status='accepted' and m.id<>new.id;
   if v_active>=v_capacity then raise exception 'This mentor has reached their current mentee capacity'; end if;
  end if;
 end if;
 return new;
end $;
revoke all on function public.tn_vlp35_check_mentor_capacity() from public,anon; grant execute on function public.tn_vlp35_check_mentor_capacity() to authenticated;
drop trigger if exists tn_vlp35_mentor_capacity_guard on public.tn_volunteer_mentorships_35;
create trigger tn_vlp35_mentor_capacity_guard before insert or update of status on public.tn_volunteer_mentorships_35 for each row execute function public.tn_vlp35_check_mentor_capacity();
create or replace function public.tn_vlp35_complete_pathway_if_eligible() returns trigger language plpgsql security invoker set search_path=public as $
declare v_user uuid; v_min_hours numeric; v_required integer; v_verified integer; v_hours numeric;
begin
 if new.verified_at is null then return new; end if;
 select e.user_id,t.minimum_service_hours,jsonb_array_length(t.competencies)
 into v_user,v_min_hours,v_required
 from public.tn_volunteer_pathway_enrollments_35 e
 join public.tn_volunteer_leadership_tracks_35 t on t.id=e.track_id
 where e.id=new.enrollment_id;
 if v_user is null then return new; end if;
 select count(*) into v_verified from public.tn_volunteer_pathway_progress_35 p where p.enrollment_id=new.enrollment_id and p.verified_at is not null;
 select coalesce(sum(h.hours),0) into v_hours from public.community_volunteer_service_hours h where h.user_id=v_user and h.status='approved';
 if v_verified>=v_required and v_hours>=v_min_hours then
  update public.tn_volunteer_pathway_enrollments_35 set status='completed',completed_at=coalesce(completed_at,now()) where id=new.enrollment_id;
 end if;
 return new;
end $;
revoke all on function public.tn_vlp35_complete_pathway_if_eligible() from public,anon;
grant execute on function public.tn_vlp35_complete_pathway_if_eligible() to authenticated;
drop trigger if exists tn_vlp35_pathway_completion on public.tn_volunteer_pathway_progress_35;
create trigger tn_vlp35_pathway_completion after insert or update of verified_at on public.tn_volunteer_pathway_progress_35 for each row execute function public.tn_vlp35_complete_pathway_if_eligible();
create index if not exists tn_vlp_enroll_user_idx on public.tn_volunteer_pathway_enrollments_35(user_id,status);
create index if not exists tn_vlp_progress_enrollment_idx on public.tn_volunteer_pathway_progress_35(enrollment_id);
create index if not exists tn_vlp_profile_mentor_idx on public.tn_volunteer_pathway_profiles_35(mentor_opt_in) where mentor_opt_in;
create index if not exists tn_vlp_mentorship_mentor_idx on public.tn_volunteer_mentorships_35(mentor_user_id,status);
create index if not exists tn_vlp_portfolio_user_idx on public.tn_volunteer_portfolio_entries_35(user_id,is_public);
create index if not exists tn_vlp_endorsement_user_idx on public.tn_volunteer_partner_endorsements_35(volunteer_user_id,is_public);
alter table public.tn_volunteer_leadership_tracks_35 enable row level security;
alter table public.tn_volunteer_pathway_enrollments_35 enable row level security;
alter table public.tn_volunteer_pathway_progress_35 enable row level security;
alter table public.tn_volunteer_pathway_profiles_35 enable row level security;
alter table public.tn_volunteer_mentorships_35 enable row level security;
alter table public.tn_volunteer_portfolio_entries_35 enable row level security;
alter table public.tn_volunteer_partner_endorsements_35 enable row level security;
drop policy if exists "Active leadership tracks are readable" on public.tn_volunteer_leadership_tracks_35;
create policy "Active leadership tracks are readable" on public.tn_volunteer_leadership_tracks_35 for select to anon,authenticated using(is_active or (select crowrules_is_admin()));
drop policy if exists "Admins manage leadership tracks" on public.tn_volunteer_leadership_tracks_35;
create policy "Admins manage leadership tracks" on public.tn_volunteer_leadership_tracks_35 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));
drop policy if exists "Members view own pathway enrollments" on public.tn_volunteer_pathway_enrollments_35;
create policy "Members view own pathway enrollments" on public.tn_volunteer_pathway_enrollments_35 for select to authenticated using(user_id=(select auth.uid()) or (select crowrules_is_admin()));
drop policy if exists "Members enroll themselves" on public.tn_volunteer_pathway_enrollments_35;
create policy "Members enroll themselves" on public.tn_volunteer_pathway_enrollments_35 for insert to authenticated with check(user_id=(select auth.uid()) and status='active');
drop policy if exists "Members update own pathway enrollment" on public.tn_volunteer_pathway_enrollments_35;
create policy "Members update own pathway enrollment" on public.tn_volunteer_pathway_enrollments_35 for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()) and status in ('active','paused','withdrawn'));
drop policy if exists "Admins manage pathway enrollments" on public.tn_volunteer_pathway_enrollments_35;
create policy "Admins manage pathway enrollments" on public.tn_volunteer_pathway_enrollments_35 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));
drop policy if exists "Members view own competency progress" on public.tn_volunteer_pathway_progress_35;
create policy "Members view own competency progress" on public.tn_volunteer_pathway_progress_35 for select to authenticated using(exists(select 1 from public.tn_volunteer_pathway_enrollments_35 e where e.id=enrollment_id and e.user_id=(select auth.uid())) or (select crowrules_is_admin()));
drop policy if exists "Members submit own competency evidence" on public.tn_volunteer_pathway_progress_35;
create policy "Members submit own competency evidence" on public.tn_volunteer_pathway_progress_35 for insert to authenticated with check(exists(select 1 from public.tn_volunteer_pathway_enrollments_35 e where e.id=enrollment_id and e.user_id=(select auth.uid())) and verified_by is null and verified_at is null);
drop policy if exists "Members update own unverified competency evidence" on public.tn_volunteer_pathway_progress_35;
create policy "Members update own unverified competency evidence" on public.tn_volunteer_pathway_progress_35 for update to authenticated using(exists(select 1 from public.tn_volunteer_pathway_enrollments_35 e where e.id=enrollment_id and e.user_id=(select auth.uid())) and verified_at is null) with check(exists(select 1 from public.tn_volunteer_pathway_enrollments_35 e where e.id=enrollment_id and e.user_id=(select auth.uid())) and verified_by is null and verified_at is null);
drop policy if exists "Admins verify pathway competencies" on public.tn_volunteer_pathway_progress_35;
create policy "Admins verify pathway competencies" on public.tn_volunteer_pathway_progress_35 for update to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()) and (verified_by is null or verified_by=(select auth.uid())));
drop policy if exists "Members view mentor directory and own profile" on public.tn_volunteer_pathway_profiles_35;
create policy "Members view mentor directory and own profile" on public.tn_volunteer_pathway_profiles_35 for select to authenticated using(user_id=(select auth.uid()) or mentor_opt_in or (select crowrules_is_admin()));
drop policy if exists "Members manage own pathway profile" on public.tn_volunteer_pathway_profiles_35;
create policy "Members manage own pathway profile" on public.tn_volunteer_pathway_profiles_35 for insert to authenticated with check(user_id=(select auth.uid()));
drop policy if exists "Members update own pathway profile" on public.tn_volunteer_pathway_profiles_35;
create policy "Members update own pathway profile" on public.tn_volunteer_pathway_profiles_35 for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
drop policy if exists "Mentorship participants view requests" on public.tn_volunteer_mentorships_35;
create policy "Mentorship participants view requests" on public.tn_volunteer_mentorships_35 for select to authenticated using(mentor_user_id=(select auth.uid()) or mentee_user_id=(select auth.uid()) or (select crowrules_is_admin()));
drop policy if exists "Members request mentorship" on public.tn_volunteer_mentorships_35;
create policy "Members request mentorship" on public.tn_volunteer_mentorships_35 for insert to authenticated with check(mentee_user_id=(select auth.uid()) and status='requested' and exists(select 1 from public.tn_volunteer_pathway_profiles_35 p where p.user_id=mentor_user_id and p.mentor_opt_in));
drop policy if exists "Mentors respond to requests" on public.tn_volunteer_mentorships_35;
create policy "Mentors respond to requests" on public.tn_volunteer_mentorships_35 for update to authenticated using(mentor_user_id=(select auth.uid())) with check(mentor_user_id=(select auth.uid()) and status in ('accepted','declined','completed'));
drop policy if exists "Mentees cancel requests" on public.tn_volunteer_mentorships_35;
create policy "Mentees cancel requests" on public.tn_volunteer_mentorships_35 for update to authenticated using(mentee_user_id=(select auth.uid()) and status='requested') with check(mentee_user_id=(select auth.uid()) and status='cancelled');
drop policy if exists "Admins manage mentorships" on public.tn_volunteer_mentorships_35;
create policy "Admins manage mentorships" on public.tn_volunteer_mentorships_35 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));
drop policy if exists "Public portfolios and owner access" on public.tn_volunteer_portfolio_entries_35;
create policy "Public portfolios and owner access" on public.tn_volunteer_portfolio_entries_35 for select to anon,authenticated using(is_public or user_id=(select auth.uid()) or (select crowrules_is_admin()));
drop policy if exists "Members create own portfolio entries" on public.tn_volunteer_portfolio_entries_35;
create policy "Members create own portfolio entries" on public.tn_volunteer_portfolio_entries_35 for insert to authenticated with check(user_id=(select auth.uid()) and (service_hours_id is null or exists(select 1 from public.community_volunteer_service_hours h where h.id=service_hours_id and h.user_id=(select auth.uid()) and h.status='approved')) and (certificate_id is null or exists(select 1 from public.cr_academy_certificates_18 c where c.id=certificate_id and c.user_id=(select auth.uid()) and c.revoked_at is null)));
drop policy if exists "Members update own portfolio entries" on public.tn_volunteer_portfolio_entries_35;
create policy "Members update own portfolio entries" on public.tn_volunteer_portfolio_entries_35 for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
drop policy if exists "Members delete own portfolio entries" on public.tn_volunteer_portfolio_entries_35;
create policy "Members delete own portfolio entries" on public.tn_volunteer_portfolio_entries_35 for delete to authenticated using(user_id=(select auth.uid()));
drop policy if exists "Public endorsements and recipient access" on public.tn_volunteer_partner_endorsements_35;
create policy "Public endorsements and recipient access" on public.tn_volunteer_partner_endorsements_35 for select to anon,authenticated using(is_public or volunteer_user_id=(select auth.uid()) or issued_by=(select auth.uid()) or (select crowrules_is_admin()));
drop policy if exists "Partner managers issue endorsements" on public.tn_volunteer_partner_endorsements_35;
create policy "Partner managers issue endorsements" on public.tn_volunteer_partner_endorsements_35 for insert to authenticated with check(issued_by=(select auth.uid()) and volunteer_user_id<>(select auth.uid()) and exists(select 1 from public.tn_partner_members m join public.tn_partner_organizations o on o.id=m.organization_id where m.organization_id=tn_volunteer_partner_endorsements_35.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager') and o.status='approved' and o.verification_status='verified'));
drop policy if exists "Recipients manage endorsement visibility" on public.tn_volunteer_partner_endorsements_35;
create policy "Recipients manage endorsement visibility" on public.tn_volunteer_partner_endorsements_35 for update to authenticated using(volunteer_user_id=(select auth.uid())) with check(volunteer_user_id=(select auth.uid()));
drop policy if exists "Admins manage partner endorsements" on public.tn_volunteer_partner_endorsements_35;
create policy "Admins manage partner endorsements" on public.tn_volunteer_partner_endorsements_35 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));
revoke update on public.tn_volunteer_partner_endorsements_35 from authenticated;
grant update(is_public) on public.tn_volunteer_partner_endorsements_35 to authenticated;
revoke update on public.tn_volunteer_mentorships_35 from authenticated;
grant update(status,mentor_note) on public.tn_volunteer_mentorships_35 to authenticated;
grant select on public.tn_volunteer_leadership_tracks_35 to anon,authenticated;
grant select on public.tn_volunteer_portfolio_entries_35,public.tn_volunteer_partner_endorsements_35 to anon;
grant all on public.tn_volunteer_leadership_tracks_35,public.tn_volunteer_pathway_enrollments_35,public.tn_volunteer_pathway_progress_35,public.tn_volunteer_pathway_profiles_35,public.tn_volunteer_mentorships_35,public.tn_volunteer_portfolio_entries_35,public.tn_volunteer_partner_endorsements_35 to authenticated;
revoke update on public.tn_volunteer_partner_endorsements_35 from authenticated;
grant update(is_public) on public.tn_volunteer_partner_endorsements_35 to authenticated;
revoke update on public.tn_volunteer_mentorships_35 from authenticated;
grant update(status,mentor_note) on public.tn_volunteer_mentorships_35 to authenticated;
insert into public.tn_volunteer_leadership_tracks_35(title,slug,description,level,competencies,minimum_service_hours) values
('Community Team Leader','community-team-leader','Build the skills to coordinate volunteers, communicate clearly, and support reliable team delivery.','emerging','[{"key":"briefing","title":"Lead a volunteer briefing","description":"Prepare and deliver a clear role and safety briefing."},{"key":"coordination","title":"Coordinate a team","description":"Assign tasks, confirm coverage, and support volunteers."},{"key":"communication","title":"Communicate with partners","description":"Share timely updates and escalate issues appropriately."}]'::jsonb,10),
('Event Captain','event-captain','Prepare to lead event-day operations, guest experience, check-in, and incident escalation.','developing','[{"key":"run_of_show","title":"Manage an event run-of-show","description":"Coordinate the event timeline and volunteer positions."},{"key":"guest_support","title":"Support guest experience","description":"Coordinate welcoming, accessibility, and attendee support."},{"key":"incident_response","title":"Escalate an incident","description":"Use the designated escalation and reporting process."}]'::jsonb,20),
('Community Ambassador','community-ambassador','Represent community partners with care through outreach, listening, and responsible referrals.','advanced','[{"key":"outreach","title":"Conduct respectful outreach","description":"Use consent-based communication and active listening."},{"key":"referrals","title":"Make responsible referrals","description":"Connect people to appropriate partner services without overpromising."},{"key":"stewardship","title":"Build partner trust","description":"Follow through, protect privacy, and communicate impact."}]'::jsonb,30)
on conflict(slug) do nothing;
