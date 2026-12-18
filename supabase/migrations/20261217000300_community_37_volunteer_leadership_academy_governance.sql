-- Community 37.0 — Volunteer Leadership Academy & Governance
-- Private ballots; only aggregate tallies are exposed after elections close.
create table if not exists public.tn_gov_elections_37 (
 id uuid primary key default gen_random_uuid(), title text not null check(length(trim(title)) between 3 and 160),
 description text not null default '', eligibility text not null default 'all_members' check(eligibility in ('all_members','leadership_only','council_only')),
 nominations_open_at timestamptz, nominations_close_at timestamptz, voting_opens_at timestamptz, voting_closes_at timestamptz,
 election_status text not null default 'draft' check(election_status in ('draft','nominations','voting','closed','cancelled')),
 created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 check(nominations_close_at is null or nominations_open_at is null or nominations_close_at>=nominations_open_at),
 check(voting_closes_at is null or voting_opens_at is null or voting_closes_at>=voting_opens_at)
);
create table if not exists public.tn_gov_candidates_37 (
 id uuid primary key default gen_random_uuid(), election_id uuid not null references public.tn_gov_elections_37(id) on delete cascade,
 candidate_user_id uuid not null references auth.users(id) on delete cascade, statement text not null default '',
 nomination_status text not null default 'pending' check(nomination_status in ('pending','approved','declined','withdrawn')),
 reviewed_by uuid references auth.users(id), reviewed_at timestamptz, created_at timestamptz not null default now(),
 unique(election_id,candidate_user_id)
);
create table if not exists public.tn_gov_ballots_37 (
 id uuid primary key default gen_random_uuid(), election_id uuid not null references public.tn_gov_elections_37(id) on delete cascade,
 candidate_id uuid not null references public.tn_gov_candidates_37(id) on delete cascade,
 voter_user_id uuid not null references auth.users(id) on delete cascade, cast_at timestamptz not null default now(),
 unique(election_id,voter_user_id)
);
create table if not exists public.tn_gov_election_tallies_37 (
 election_id uuid not null references public.tn_gov_elections_37(id) on delete cascade,
 candidate_id uuid not null references public.tn_gov_candidates_37(id) on delete cascade,
 vote_count bigint not null default 0 check(vote_count>=0), updated_at timestamptz not null default now(),
 primary key(election_id,candidate_id)
);
create table if not exists public.tn_gov_motions_37 (
 id uuid primary key default gen_random_uuid(), title text not null check(length(trim(title)) between 3 and 180),
 motion_text text not null default '', session_id uuid references public.tn_vl_council_sessions_36(id) on delete set null,
 voting_opens_at timestamptz not null default now(), voting_closes_at timestamptz,
 motion_status text not null default 'draft' check(motion_status in ('draft','open','closed','adopted','rejected','withdrawn')),
 quorum_required integer not null default 1 check(quorum_required between 1 and 500),
 created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 check(voting_closes_at is null or voting_closes_at>=voting_opens_at)
);
create table if not exists public.tn_gov_votes_37 (
 id uuid primary key default gen_random_uuid(), motion_id uuid not null references public.tn_gov_motions_37(id) on delete cascade,
 voter_user_id uuid not null references auth.users(id) on delete cascade, vote_choice text not null check(vote_choice in ('yes','no','abstain')),
 cast_at timestamptz not null default now(), unique(motion_id,voter_user_id)
);
create table if not exists public.tn_gov_motion_tallies_37 (
 motion_id uuid not null references public.tn_gov_motions_37(id) on delete cascade,
 vote_choice text not null check(vote_choice in ('yes','no','abstain')), vote_count bigint not null default 0 check(vote_count>=0),
 updated_at timestamptz not null default now(), primary key(motion_id,vote_choice)
);
create table if not exists public.tn_gov_policies_37 (
 id uuid primary key default gen_random_uuid(), policy_key text not null unique,
 title text not null check(length(trim(title)) between 3 and 180), summary text not null default '',
 policy_status text not null default 'draft' check(policy_status in ('draft','in_review','published','retired')),
 current_version_id uuid, owner_user_id uuid references auth.users(id), next_review_at date,
 created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.tn_gov_policy_versions_37 (
 id uuid primary key default gen_random_uuid(), policy_id uuid not null references public.tn_gov_policies_37(id) on delete cascade,
 version_number integer not null check(version_number>0), body text not null, change_summary text not null default '',
 approval_status text not null default 'draft' check(approval_status in ('draft','submitted','approved','rejected')),
 effective_at date, approved_by uuid references auth.users(id), approved_at timestamptz,
 created_by uuid not null references auth.users(id), created_at timestamptz not null default now(),
 unique(policy_id,version_number)
);
do $gov$ begin
 if not exists(select 1 from pg_constraint where conname='tn_gov_policies_37_current_version_fk') then
  alter table public.tn_gov_policies_37 add constraint tn_gov_policies_37_current_version_fk foreign key(current_version_id) references public.tn_gov_policy_versions_37(id) on delete set null;
 end if;
end $gov$;
alter table public.tn_gov_motions_37 add column if not exists quorum_required integer not null default 1 check(quorum_required between 1 and 500);
do $gov$ begin
 if not exists(select 1 from pg_constraint where conname='tn_gov_documents_37_file_url_https') then
  alter table public.tn_gov_documents_37 add constraint tn_gov_documents_37_file_url_https check(file_url ~ '^https://');
 end if;
end $gov$;
create table if not exists public.tn_gov_documents_37 (
 id uuid primary key default gen_random_uuid(), title text not null check(length(trim(title)) between 3 and 180),
 document_type text not null check(document_type in ('bylaws','procedure','minutes','resolution','report','other')),
 description text not null default '', file_url text not null, visibility text not null default 'admin' check(visibility in ('public','members','council','admin')),
 document_status text not null default 'active' check(document_status in ('draft','active','archived')),
 version_label text not null default '1.0', published_at timestamptz, uploaded_by uuid not null references auth.users(id), created_at timestamptz not null default now(), check(file_url ~ '^https://')
);
create table if not exists public.tn_gov_attestations_37 (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
 attestation_type text not null check(attestation_type in ('policy','code_of_conduct','governance_training')),
 policy_version_id uuid references public.tn_gov_policy_versions_37(id) on delete cascade,
 statement text not null default '', acknowledged_at timestamptz not null default now(),
 unique(user_id,attestation_type,policy_version_id)
);
create unique index if not exists tn_gov37_code_ack_once on public.tn_gov_attestations_37(user_id,attestation_type) where attestation_type='code_of_conduct';
create table if not exists public.tn_gov_conflicts_37 (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
 declaration text not null check(length(trim(declaration)) between 5 and 4000),
 status text not null default 'submitted' check(status in ('submitted','under_review','managed','closed')),
 reviewed_by uuid references auth.users(id), review_note text not null default '', reviewed_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.tn_gov_audit_37 (
 id bigint generated always as identity primary key, actor_user_id uuid references auth.users(id) on delete set null,
 action text not null, resource_type text not null, resource_id uuid, detail jsonb not null default '{}'::jsonb,
 created_at timestamptz not null default now()
);
create index if not exists tn_gov37_election_status_idx on public.tn_gov_elections_37(election_status,voting_closes_at);
create index if not exists tn_gov37_candidates_idx on public.tn_gov_candidates_37(election_id,nomination_status);
create index if not exists tn_gov37_ballots_idx on public.tn_gov_ballots_37(election_id);
create index if not exists tn_gov37_motions_idx on public.tn_gov_motions_37(motion_status,voting_closes_at);
create index if not exists tn_gov37_policy_status_idx on public.tn_gov_policies_37(policy_status,next_review_at);
create index if not exists tn_gov37_attest_user_idx on public.tn_gov_attestations_37(user_id,acknowledged_at desc);
create index if not exists tn_gov37_conflicts_user_idx on public.tn_gov_conflicts_37(user_id,created_at desc);
create index if not exists tn_gov37_audit_created_idx on public.tn_gov_audit_37(created_at desc);

create or replace function public.tn_gov37_count_ballot() returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
begin
 insert into public.tn_gov_election_tallies_37(election_id,candidate_id,vote_count,updated_at)
 values(new.election_id,new.candidate_id,1,now())
 on conflict(election_id,candidate_id) do update set vote_count=public.tn_gov_election_tallies_37.vote_count+1,updated_at=now();
 return new;
end; $$;
create or replace function public.tn_gov37_count_motion_vote() returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
begin
 insert into public.tn_gov_motion_tallies_37(motion_id,vote_choice,vote_count,updated_at)
 values(new.motion_id,new.vote_choice,1,now())
 on conflict(motion_id,vote_choice) do update set vote_count=public.tn_gov_motion_tallies_37.vote_count+1,updated_at=now();
 return new;
end; $$;
create or replace function public.tn_gov37_enforce_quorum() returns trigger language plpgsql security definer set search_path=public,pg_temp as $gov$
declare votes bigint;
begin
 if new.motion_status in ('adopted','rejected') and old.motion_status is distinct from new.motion_status then
  select coalesce(sum(vote_count),0) into votes from public.tn_gov_motion_tallies_37 where motion_id=new.id;
  if votes<new.quorum_required then raise exception 'Council quorum not met: % of % votes received',votes,new.quorum_required; end if;
 end if;
 return new;
end; $gov$;
create or replace function public.tn_gov37_write_audit() returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
declare row_data jsonb;
begin
 if tg_op='DELETE' then row_data:=to_jsonb(old); else row_data:=to_jsonb(new); end if;
 insert into public.tn_gov_audit_37(actor_user_id,action,resource_type,resource_id,detail)
 values(auth.uid(),lower(tg_op),tg_table_name,nullif(row_data->>'id','')::uuid,
 jsonb_build_object('status',coalesce(row_data->>'election_status',row_data->>'motion_status',row_data->>'policy_status',row_data->>'approval_status',row_data->>'document_status',row_data->>'nomination_status',row_data->>'status')));
 if tg_op='DELETE' then return old; else return new; end if;
end; $$;
revoke all on function public.tn_gov37_count_ballot() from public,anon,authenticated;
revoke all on function public.tn_gov37_count_motion_vote() from public,anon,authenticated;
revoke all on function public.tn_gov37_write_audit() from public,anon,authenticated;
revoke all on function public.tn_gov37_enforce_quorum() from public,anon,authenticated;
drop trigger if exists tn_gov37_ballot_tally on public.tn_gov_ballots_37;
create trigger tn_gov37_ballot_tally after insert on public.tn_gov_ballots_37 for each row execute function public.tn_gov37_count_ballot();
drop trigger if exists tn_gov37_motion_tally on public.tn_gov_votes_37;
create trigger tn_gov37_motion_tally after insert on public.tn_gov_votes_37 for each row execute function public.tn_gov37_count_motion_vote();
drop trigger if exists tn_gov37_motion_quorum on public.tn_gov_motions_37;
create trigger tn_gov37_motion_quorum before update of motion_status on public.tn_gov_motions_37 for each row execute function public.tn_gov37_enforce_quorum();
drop trigger if exists tn_gov37_audit_elections on public.tn_gov_elections_37;
create trigger tn_gov37_audit_elections after insert or update or delete on public.tn_gov_elections_37 for each row execute function public.tn_gov37_write_audit();
drop trigger if exists tn_gov37_audit_candidates on public.tn_gov_candidates_37;
create trigger tn_gov37_audit_candidates after insert or update or delete on public.tn_gov_candidates_37 for each row execute function public.tn_gov37_write_audit();
drop trigger if exists tn_gov37_audit_motions on public.tn_gov_motions_37;
create trigger tn_gov37_audit_motions after insert or update or delete on public.tn_gov_motions_37 for each row execute function public.tn_gov37_write_audit();
drop trigger if exists tn_gov37_audit_policies on public.tn_gov_policies_37;
create trigger tn_gov37_audit_policies after insert or update or delete on public.tn_gov_policies_37 for each row execute function public.tn_gov37_write_audit();
drop trigger if exists tn_gov37_audit_policy_versions on public.tn_gov_policy_versions_37;
create trigger tn_gov37_audit_policy_versions after insert or update or delete on public.tn_gov_policy_versions_37 for each row execute function public.tn_gov37_write_audit();
drop trigger if exists tn_gov37_audit_documents on public.tn_gov_documents_37;
create trigger tn_gov37_audit_documents after insert or update or delete on public.tn_gov_documents_37 for each row execute function public.tn_gov37_write_audit();
drop trigger if exists tn_gov37_audit_conflicts on public.tn_gov_conflicts_37;
create trigger tn_gov37_audit_conflicts after insert or update or delete on public.tn_gov_conflicts_37 for each row execute function public.tn_gov37_write_audit();
drop trigger if exists tn_gov37_audit_attestations on public.tn_gov_attestations_37;
create trigger tn_gov37_audit_attestations after insert or update or delete on public.tn_gov_attestations_37 for each row execute function public.tn_gov37_write_audit();

do $$ declare t text; begin
 foreach t in array array['tn_gov_elections_37','tn_gov_candidates_37','tn_gov_ballots_37','tn_gov_election_tallies_37','tn_gov_motions_37','tn_gov_votes_37','tn_gov_motion_tallies_37','tn_gov_policies_37','tn_gov_policy_versions_37','tn_gov_documents_37','tn_gov_attestations_37','tn_gov_conflicts_37','tn_gov_audit_37'] loop
 execute format('alter table public.%I enable row level security',t);
 execute format('grant select,insert,update,delete on public.%I to authenticated',t);
 end loop;
end $$;
revoke insert on public.tn_gov_audit_37 from authenticated;

drop policy if exists "Published elections visible to members" on public.tn_gov_elections_37;
create policy "Published elections visible to members" on public.tn_gov_elections_37 for select to authenticated using(election_status in ('nominations','voting','closed') or (select crowrules_is_admin()));
drop policy if exists "Admins manage elections" on public.tn_gov_elections_37;
create policy "Admins manage elections" on public.tn_gov_elections_37 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));
drop policy if exists "Candidates visible for active elections" on public.tn_gov_candidates_37;
create policy "Candidates visible for active elections" on public.tn_gov_candidates_37 for select to authenticated using((select crowrules_is_admin()) or candidate_user_id=(select auth.uid()) or exists(select 1 from public.tn_gov_elections_37 e where e.id=election_id and e.election_status in ('nominations','voting','closed')));
drop policy if exists "Members nominate themselves during window" on public.tn_gov_candidates_37;
create policy "Members nominate themselves during window" on public.tn_gov_candidates_37 for insert to authenticated with check(
 candidate_user_id=(select auth.uid()) and nomination_status='pending' and exists(
  select 1 from public.tn_gov_elections_37 e where e.id=election_id and e.election_status='nominations'
  and now() between coalesce(e.nominations_open_at,now()) and coalesce(e.nominations_close_at,'infinity'::timestamptz)
  and (e.eligibility='all_members'
   or (e.eligibility='leadership_only' and exists(select 1 from public.tn_vl_appointments_36 a where a.volunteer_user_id=(select auth.uid()) and a.status='active'))
   or (e.eligibility='council_only' and exists(select 1 from public.tn_vl_appointments_36 a where a.volunteer_user_id=(select auth.uid()) and a.status='active' and a.leadership_level in ('council_member','director'))))
 )
);
revoke update on public.tn_gov_candidates_37 from authenticated;
grant update(statement) on public.tn_gov_candidates_37 to authenticated;
grant update(nomination_status,reviewed_by,reviewed_at) on public.tn_gov_candidates_37 to authenticated;
drop policy if exists "Candidates edit own pending statement" on public.tn_gov_candidates_37;
create policy "Candidates edit own pending statement" on public.tn_gov_candidates_37 for update to authenticated using(candidate_user_id=(select auth.uid()) and nomination_status='pending') with check(candidate_user_id=(select auth.uid()) and nomination_status='pending');
drop policy if exists "Admins review nominations" on public.tn_gov_candidates_37;
create policy "Admins review nominations" on public.tn_gov_candidates_37 for update to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));
drop policy if exists "Voters cast one private ballot" on public.tn_gov_ballots_37;
create policy "Voters cast one private ballot" on public.tn_gov_ballots_37 for insert to authenticated with check(voter_user_id=(select auth.uid()) and exists(select 1 from public.tn_gov_elections_37 e where e.id=tn_gov_ballots_37.election_id and e.election_status='voting' and now() between coalesce(e.voting_opens_at,now()) and coalesce(e.voting_closes_at,'infinity'::timestamptz) and (e.eligibility='all_members' or (e.eligibility='leadership_only' and exists(select 1 from public.tn_vl_appointments_36 a where a.volunteer_user_id=(select auth.uid()) and a.status='active')) or (e.eligibility='council_only' and exists(select 1 from public.tn_vl_appointments_36 a where a.volunteer_user_id=(select auth.uid()) and a.status='active' and a.leadership_level in ('council_member','director')))) and exists(select 1 from public.tn_gov_candidates_37 c where c.id=tn_gov_ballots_37.candidate_id and c.election_id=tn_gov_ballots_37.election_id and c.nomination_status='approved')));
drop policy if exists "Voters see only own ballot receipt" on public.tn_gov_ballots_37;
create policy "Voters see only own ballot receipt" on public.tn_gov_ballots_37 for select to authenticated using(voter_user_id=(select auth.uid()));
drop policy if exists "Election results visible after close" on public.tn_gov_election_tallies_37;
create policy "Election results visible after close" on public.tn_gov_election_tallies_37 for select to authenticated using(exists(select 1 from public.tn_gov_elections_37 e where e.id=election_id and e.election_status='closed') or (select crowrules_is_admin()));
drop policy if exists "Admins manage motions" on public.tn_gov_motions_37;
create policy "Admins manage motions" on public.tn_gov_motions_37 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));
drop policy if exists "Council members view motions" on public.tn_gov_motions_37;
create policy "Council members view motions" on public.tn_gov_motions_37 for select to authenticated using((select crowrules_is_admin()) or exists(select 1 from public.tn_vl_appointments_36 a where a.volunteer_user_id=(select auth.uid()) and a.status='active' and a.leadership_level in ('council_member','director')));
drop policy if exists "Council members cast private votes" on public.tn_gov_votes_37;
create policy "Council members cast private votes" on public.tn_gov_votes_37 for insert to authenticated with check(voter_user_id=(select auth.uid()) and exists(select 1 from public.tn_vl_appointments_36 a where a.volunteer_user_id=(select auth.uid()) and a.status='active' and a.leadership_level in ('council_member','director')) and exists(select 1 from public.tn_gov_motions_37 m where m.id=motion_id and m.motion_status='open' and now() between m.voting_opens_at and coalesce(m.voting_closes_at,'infinity'::timestamptz)));
drop policy if exists "Council members see own vote receipt" on public.tn_gov_votes_37;
create policy "Council members see own vote receipt" on public.tn_gov_votes_37 for select to authenticated using(voter_user_id=(select auth.uid()));
drop policy if exists "Motion tally visible to council" on public.tn_gov_motion_tallies_37;
create policy "Motion tally visible to council" on public.tn_gov_motion_tallies_37 for select to authenticated using((select crowrules_is_admin()) or exists(select 1 from public.tn_vl_appointments_36 a where a.volunteer_user_id=(select auth.uid()) and a.status='active' and a.leadership_level in ('council_member','director')));
drop policy if exists "Policies visible when published" on public.tn_gov_policies_37;
create policy "Policies visible when published" on public.tn_gov_policies_37 for select to authenticated using(policy_status='published' or (select crowrules_is_admin()));
drop policy if exists "Admins manage policies" on public.tn_gov_policies_37;
create policy "Admins manage policies" on public.tn_gov_policies_37 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));
drop policy if exists "Policy versions visible by status" on public.tn_gov_policy_versions_37;
create policy "Policy versions visible by status" on public.tn_gov_policy_versions_37 for select to authenticated using(approval_status='approved' or (select crowrules_is_admin()));
drop policy if exists "Admins manage policy versions" on public.tn_gov_policy_versions_37;
create policy "Admins manage policy versions" on public.tn_gov_policy_versions_37 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));
drop policy if exists "Documents visibility follows audience" on public.tn_gov_documents_37;
create policy "Documents visibility follows audience" on public.tn_gov_documents_37 for select to authenticated using(document_status='active' and (visibility in ('public','members') or (visibility='council' and exists(select 1 from public.tn_vl_appointments_36 a where a.volunteer_user_id=(select auth.uid()) and a.status='active' and a.leadership_level in ('council_member','director'))) or (visibility='admin' and (select crowrules_is_admin()))));
drop policy if exists "Admins manage governance documents" on public.tn_gov_documents_37;
create policy "Admins manage governance documents" on public.tn_gov_documents_37 for all to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));
drop policy if exists "Members view own attestations and admins view all" on public.tn_gov_attestations_37;
create policy "Members view own attestations and admins view all" on public.tn_gov_attestations_37 for select to authenticated using(user_id=(select auth.uid()) or (select crowrules_is_admin()));
drop policy if exists "Members acknowledge published policies and conduct" on public.tn_gov_attestations_37;
create policy "Members acknowledge published policies and conduct" on public.tn_gov_attestations_37 for insert to authenticated with check(
 user_id=(select auth.uid()) and (
  (attestation_type='code_of_conduct' and policy_version_id is null)
  or (attestation_type='governance_training' and policy_version_id is null)
  or (attestation_type='policy' and exists(select 1 from public.tn_gov_policy_versions_37 v join public.tn_gov_policies_37 p on p.id=v.policy_id where v.id=policy_version_id and v.approval_status='approved' and p.policy_status='published'))
 )
);
drop policy if exists "Members manage own conflict declarations" on public.tn_gov_conflicts_37;
create policy "Members manage own conflict declarations" on public.tn_gov_conflicts_37 for select to authenticated using(user_id=(select auth.uid()) or (select crowrules_is_admin()));
drop policy if exists "Members submit conflict declarations" on public.tn_gov_conflicts_37;
create policy "Members submit conflict declarations" on public.tn_gov_conflicts_37 for insert to authenticated with check(user_id=(select auth.uid()));
drop policy if exists "Admins review conflict declarations" on public.tn_gov_conflicts_37;
create policy "Admins review conflict declarations" on public.tn_gov_conflicts_37 for update to authenticated using((select crowrules_is_admin())) with check((select crowrules_is_admin()));
drop policy if exists "Admins view governance audit" on public.tn_gov_audit_37;
create policy "Admins view governance audit" on public.tn_gov_audit_37 for select to authenticated using((select crowrules_is_admin()));
