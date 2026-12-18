-- Golden Crow Awards schema for the selected Tacoma Nights member_profiles/is_moderator database.
-- Additive only: no existing member, badge, group, challenge, or authentication data is modified.

create table if not exists public.community_golden_crow_seasons (
 award_year integer primary key check(award_year between 2026 and 2100),
 title text not null check(char_length(btrim(title)) between 3 and 120),
 description text not null default '',
 phase text not null default 'draft' check(phase in('draft','nominations','judging','voting','closed','archived')),
 nominations_open_at timestamptz, nominations_close_at timestamptz,
 voting_open_at timestamptz, voting_close_at timestamptz,
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(), finalized_at timestamptz,
 check(nominations_close_at is null or nominations_open_at is null or nominations_close_at>nominations_open_at),
 check(voting_close_at is null or voting_open_at is null or voting_close_at>voting_open_at)
);
create table if not exists public.community_golden_crow_categories (
 id uuid primary key default gen_random_uuid(), award_year integer not null references public.community_golden_crow_seasons(award_year) on delete cascade,
 category_key text not null check(category_key ~ '^[a-z][a-z0-9_]{2,39}$'),
 title text not null check(char_length(btrim(title)) between 3 and 80), description text not null default '',
 max_finalists integer not null default 5 check(max_finalists between 2 and 10), created_at timestamptz not null default now(),
 unique(award_year,category_key), unique(id,award_year,category_key)
);
create table if not exists public.community_golden_crow_nominations (
 id uuid primary key default gen_random_uuid(), award_year integer not null, award_category text not null,
 nominee_user_id uuid not null references auth.users(id) on delete cascade,
 nominator_user_id uuid not null references auth.users(id) on delete cascade,
 statement text not null check(char_length(btrim(statement)) between 30 and 1200),
 status text not null default 'pending' check(status in('pending','approved','rejected')),
 review_note text, reviewed_by uuid references auth.users(id) on delete set null, reviewed_at timestamptz,
 created_at timestamptz not null default now(),
 unique(award_year,award_category,nominee_user_id,nominator_user_id),
 foreign key(award_year,award_category) references public.community_golden_crow_categories(award_year,category_key) on delete cascade,
 check(nominee_user_id<>nominator_user_id)
);
create table if not exists public.community_golden_crow_judges (
 award_year integer not null references public.community_golden_crow_seasons(award_year) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade, assigned_by uuid not null references auth.users(id),
 assigned_at timestamptz not null default now(), primary key(award_year,user_id)
);
create table if not exists public.community_golden_crow_judging_scores (
 id uuid primary key default gen_random_uuid(),
 nomination_id uuid not null references public.community_golden_crow_nominations(id) on delete cascade,
 judge_user_id uuid not null references auth.users(id) on delete cascade,
 score integer not null check(score between 1 and 10),
 rationale text not null check(char_length(btrim(rationale)) between 20 and 1000),
 updated_at timestamptz not null default now(), unique(nomination_id,judge_user_id)
);
create table if not exists public.community_golden_crow_votes (
 id uuid primary key default gen_random_uuid(),
 nomination_id uuid not null references public.community_golden_crow_nominations(id) on delete cascade,
 award_year integer not null, award_category text not null,
 voter_user_id uuid not null references auth.users(id) on delete cascade,
 created_at timestamptz not null default now(), unique(voter_user_id,award_year,award_category)
);
create table if not exists public.community_golden_crow_results (
 id uuid primary key default gen_random_uuid(), award_year integer not null references public.community_golden_crow_seasons(award_year) on delete cascade,
 category_id uuid not null references public.community_golden_crow_categories(id) on delete cascade,
 nomination_id uuid not null references public.community_golden_crow_nominations(id) on delete cascade,
 final_rank integer not null check(final_rank between 1 and 10), vote_count integer not null default 0,
 judge_average numeric(4,2) not null default 0, final_score numeric(6,3) not null default 0,
 is_published boolean not null default false, announced_at timestamptz, created_at timestamptz not null default now(),
 unique(award_year,category_id,final_rank), unique(award_year,nomination_id)
);
create index if not exists community_golden_crow_nominations_year_status_idx on public.community_golden_crow_nominations(award_year,status,award_category);
create index if not exists community_golden_crow_scores_nomination_idx on public.community_golden_crow_judging_scores(nomination_id);
create index if not exists community_golden_crow_results_archive_idx on public.community_golden_crow_results(award_year,is_published,final_rank);

create or replace function public.community_golden_crow_seed_categories()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.community_golden_crow_categories(award_year,category_key,title,description) values
 (new.award_year,'community_leader','Community Leader','Consistent leadership, service, and positive action.'),
 (new.award_year,'conversation_starter','Conversation Starter','Thoughtful discussions that bring neighbors together.'),
 (new.award_year,'helpful_neighbor','Helpful Neighbor','Practical support, kindness, and generosity.'),
 (new.award_year,'local_impact','Local Impact','Meaningful contributions to Tacoma and the South Sound.'),
 (new.award_year,'rising_voice','Rising Voice','An emerging contributor with a positive presence.')
 on conflict(award_year,category_key) do nothing;
 return new;
end $$;
drop trigger if exists community_golden_crow_seed_categories_trigger on public.community_golden_crow_seasons;
create trigger community_golden_crow_seed_categories_trigger after insert on public.community_golden_crow_seasons for each row execute function public.community_golden_crow_seed_categories();
revoke all on function public.community_golden_crow_seed_categories() from public,anon,authenticated;

create or replace view public.community_golden_crow_vote_totals as
select v.nomination_id,count(*)::integer as vote_count from public.community_golden_crow_votes v
join public.community_golden_crow_nominations n on n.id=v.nomination_id and n.status='approved'
group by v.nomination_id;

-- Public views expose only approved nominee information and aggregate vote totals.
create or replace view public.community_golden_crow_public_nominations as
select n.id,n.award_year,n.award_category,
 coalesce(p.display_name,p.username,'Community Member') nominee_name,
 n.statement,n.created_at,(n.nominee_user_id=auth.uid()) as is_own_nominee
from public.community_golden_crow_nominations n
left join public.member_profiles p on p.user_id=n.nominee_user_id and p.is_private=false and p.profile_visibility in('public','members')
where n.status='approved';

create or replace view public.community_golden_crow_my_nominations as
select n.id,n.award_year,n.award_category,
 coalesce(p.display_name,p.username,'Community Member') nominee_name,
 n.statement,n.status,n.created_at
from public.community_golden_crow_nominations n
left join public.member_profiles p on p.user_id=n.nominee_user_id and p.is_private=false and p.profile_visibility in('public','members')
where n.nominator_user_id=auth.uid();

create or replace view public.community_golden_crow_moderation_queue as
select n.id,n.award_year,n.award_category,
 coalesce(p.display_name,p.username,'Community Member') nominee_name,
 n.statement,n.created_at
from public.community_golden_crow_nominations n
left join public.member_profiles p on p.user_id=n.nominee_user_id and p.is_private=false and p.profile_visibility in('public','members')
where n.status='pending' and public.is_moderator();

create or replace function public.community_golden_crow_create_season(
 p_year integer,p_title text,p_description text default '',
 p_nominations_open timestamptz default null,p_nominations_close timestamptz default null,
 p_voting_open timestamptz default null,p_voting_close timestamptz default null
) returns integer language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or not public.is_moderator() then raise exception 'Moderator access required'; end if;
 if p_year is null or p_year<2026 or p_year>2100 then raise exception 'Choose a valid award year'; end if;
 if p_nominations_open is not null and p_nominations_close is not null and p_nominations_close<=p_nominations_open then raise exception 'Nomination close must follow nomination open'; end if;
 if p_voting_open is not null and p_voting_close is not null and p_voting_close<=p_voting_open then raise exception 'Voting close must follow voting open'; end if;
 insert into public.community_golden_crow_seasons(award_year,title,description,created_by,nominations_open_at,nominations_close_at,voting_open_at,voting_close_at)
 values(p_year,coalesce(nullif(btrim(p_title),''),'Golden Crow Awards '||p_year),coalesce(p_description,''),auth.uid(),p_nominations_open,p_nominations_close,p_voting_open,p_voting_close)
 on conflict(award_year) do update set title=excluded.title,description=excluded.description,nominations_open_at=excluded.nominations_open_at,
 nominations_close_at=excluded.nominations_close_at,voting_open_at=excluded.voting_open_at,voting_close_at=excluded.voting_close_at,updated_at=now()
 where public.community_golden_crow_seasons.phase='draft';
 if not exists(select 1 from public.community_golden_crow_seasons where award_year=p_year) then raise exception 'That award season is already locked'; end if;
 return p_year;
end $$;

create or replace function public.community_golden_crow_set_phase(p_year integer,p_phase text)
returns void language plpgsql security definer set search_path='' as $$
declare v_phase text;
begin
 if auth.uid() is null or not public.is_moderator() then raise exception 'Moderator access required'; end if;
 if p_phase not in('draft','nominations','judging','voting','closed') then raise exception 'Invalid award phase'; end if;
 select phase into v_phase from public.community_golden_crow_seasons where award_year=p_year for update;
 if not found then raise exception 'Award season not found'; end if;
 if v_phase='archived' then raise exception 'Archived seasons cannot be reopened'; end if;
 if v_phase<>p_phase and not ((v_phase='draft' and p_phase='nominations') or (v_phase='nominations' and p_phase='judging') or (v_phase='judging' and p_phase='voting') or (v_phase='voting' and p_phase='closed')) then raise exception 'Award phases must advance in order'; end if;
 if p_phase in('judging','voting') and not exists(select 1 from public.community_golden_crow_nominations where award_year=p_year and status='approved') then raise exception 'Approve nominations before advancing'; end if;
 if p_phase='closed' and exists(select 1 from public.community_golden_crow_seasons where award_year=p_year and voting_close_at>now()) then raise exception 'Voting window has not closed yet'; end if;
 update public.community_golden_crow_seasons set phase=p_phase,updated_at=now() where award_year=p_year;
end $$;

create or replace function public.community_golden_crow_review_nomination(p_nomination_id uuid,p_status text,p_note text default null)
returns void language plpgsql security definer set search_path='' as $$
declare v_year integer;
begin
 if auth.uid() is null or not public.is_moderator() then raise exception 'Moderator access required'; end if;
 if p_status not in('approved','rejected') then raise exception 'Choose approved or rejected'; end if;
 select award_year into v_year from public.community_golden_crow_nominations where id=p_nomination_id for update;
 if not found then raise exception 'Nomination not found'; end if;
 if not exists(select 1 from public.community_golden_crow_seasons where award_year=v_year and phase='nominations') then raise exception 'Nominations are not open'; end if;
 update public.community_golden_crow_nominations set status=p_status,review_note=left(coalesce(p_note,''),1000),reviewed_by=auth.uid(),reviewed_at=now() where id=p_nomination_id;
end $$;

create or replace function public.community_golden_crow_assign_judge(p_year integer,p_user_id uuid)
returns void language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or not public.is_moderator() then raise exception 'Moderator access required'; end if;
 if not exists(select 1 from public.community_golden_crow_seasons where award_year=p_year and phase in('nominations','judging','voting')) then raise exception 'Open award season required'; end if;
 if p_user_id is null or p_user_id=auth.uid() then raise exception 'Choose another judge account'; end if;
 if not exists(select 1 from public.member_profiles where user_id=p_user_id and is_private=false and profile_visibility in('public','members')) then raise exception 'Judge must have a visible member profile'; end if;
 insert into public.community_golden_crow_judges(award_year,user_id,assigned_by) values(p_year,p_user_id,auth.uid()) on conflict do nothing;
end $$;

create or replace function public.community_golden_crow_submit_judging_score(p_nomination_id uuid,p_score integer,p_rationale text)
returns void language plpgsql security definer set search_path='' as $$
declare v_year integer; v_phase text;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 select n.award_year,s.phase into v_year,v_phase from public.community_golden_crow_nominations n join public.community_golden_crow_seasons s using(award_year) where n.id=p_nomination_id and n.status='approved' and n.nominee_user_id<>auth.uid() and n.nominator_user_id<>auth.uid();
 if not found or v_phase not in('judging','voting') then raise exception 'Nomination is not open for judging'; end if;
 if not exists(select 1 from public.community_golden_crow_judges where award_year=v_year and user_id=auth.uid()) and not public.is_moderator() then raise exception 'Assigned judge access required'; end if;
 if p_score not between 1 and 10 or char_length(btrim(p_rationale)) not between 20 and 1000 then raise exception 'Provide a score from 1 to 10 and a 20–1000 character rationale'; end if;
 insert into public.community_golden_crow_judging_scores(nomination_id,judge_user_id,score,rationale) values(p_nomination_id,auth.uid(),p_score,btrim(p_rationale))
 on conflict(nomination_id,judge_user_id) do update set score=excluded.score,rationale=excluded.rationale,updated_at=now();
end $$;

create or replace function public.community_golden_crow_sync_vote_category()
returns trigger language plpgsql security definer set search_path='' as $$
declare v_nominee uuid;
begin
 select n.award_year,n.award_category,n.nominee_user_id into new.award_year,new.award_category,v_nominee
 from public.community_golden_crow_nominations n join public.community_golden_crow_seasons s using(award_year)
 where n.id=new.nomination_id and n.status='approved' and s.phase='voting'
 and (s.voting_open_at is null or s.voting_open_at<=now()) and (s.voting_close_at is null or s.voting_close_at>=now());
 if new.award_year is null then raise exception 'Only approved nominations in an active voting window can receive votes'; end if;
 if new.voter_user_id=v_nominee then raise exception 'You cannot vote for your own nomination'; end if;
 return new;
end $$;
drop trigger if exists community_golden_crow_vote_category_trigger on public.community_golden_crow_votes;
create trigger community_golden_crow_vote_category_trigger before insert on public.community_golden_crow_votes for each row execute function public.community_golden_crow_sync_vote_category();
revoke all on function public.community_golden_crow_sync_vote_category() from public,anon,authenticated;

create or replace function public.community_golden_crow_finalize_season(p_year integer)
returns integer language plpgsql security definer set search_path='' as $$
declare v_count integer;
begin
 if auth.uid() is null or not public.is_moderator() then raise exception 'Moderator access required'; end if;
 if not exists(select 1 from public.community_golden_crow_seasons where award_year=p_year and phase='closed') then raise exception 'Close the award season before finalizing'; end if;
 delete from public.community_golden_crow_results where award_year=p_year;
 insert into public.community_golden_crow_results(award_year,category_id,nomination_id,final_rank,vote_count,judge_average,final_score,is_published,announced_at)
 with scores as (
  select n.id,n.award_year,c.id category_id,coalesce(v.vote_count,0)::integer vote_count,
   coalesce(j.judge_average,5)::numeric(4,2) judge_average,
   coalesce(v.vote_count::numeric/nullif(max(v.vote_count) over(partition by n.award_category),0),0)*0.5+coalesce(j.judge_average,5)/10.0*0.5 final_score
  from public.community_golden_crow_nominations n join public.community_golden_crow_categories c on c.award_year=n.award_year and c.category_key=n.award_category
  left join public.community_golden_crow_vote_totals v on v.nomination_id=n.id
  left join(select nomination_id,avg(score)::numeric(4,2) judge_average from public.community_golden_crow_judging_scores group by nomination_id) j on j.nomination_id=n.id
  where n.award_year=p_year and n.status='approved'
 ), ranked as(select *,row_number() over(partition by category_id order by final_score desc,vote_count desc,judge_average desc,id) rank from scores)
 select award_year,category_id,id,rank,vote_count,judge_average,final_score,true,now() from ranked where rank<=3;
 get diagnostics v_count=row_count;
 update public.community_golden_crow_seasons set phase='archived',finalized_at=now(),updated_at=now() where award_year=p_year;
 return v_count;
end $$;

create or replace view public.community_golden_crow_public_results as
select r.id,r.award_year,r.final_rank,r.vote_count,r.judge_average,r.final_score,r.announced_at,
 c.category_key,c.title category_title,coalesce(p.display_name,p.username,'Community Member') nominee_name
from public.community_golden_crow_results r
join public.community_golden_crow_categories c on c.id=r.category_id
join public.community_golden_crow_nominations n on n.id=r.nomination_id
left join public.member_profiles p on p.user_id=n.nominee_user_id and p.is_private=false and p.profile_visibility in('public','members')
where r.is_published=true;

alter table public.community_golden_crow_seasons enable row level security;
alter table public.community_golden_crow_categories enable row level security;
alter table public.community_golden_crow_nominations enable row level security;
alter table public.community_golden_crow_judges enable row level security;
alter table public.community_golden_crow_judging_scores enable row level security;
alter table public.community_golden_crow_votes enable row level security;
alter table public.community_golden_crow_results enable row level security;

drop policy if exists golden_crow_seasons_visible on public.community_golden_crow_seasons;
create policy golden_crow_seasons_visible on public.community_golden_crow_seasons for select to anon,authenticated using(phase<>'draft' or public.is_moderator());
drop policy if exists golden_crow_seasons_moderator_manage on public.community_golden_crow_seasons;
create policy golden_crow_seasons_moderator_manage on public.community_golden_crow_seasons for all to authenticated using(public.is_moderator()) with check(public.is_moderator());
drop policy if exists golden_crow_categories_visible on public.community_golden_crow_categories;
create policy golden_crow_categories_visible on public.community_golden_crow_categories for select to anon,authenticated using(exists(select 1 from public.community_golden_crow_seasons s where s.award_year=community_golden_crow_categories.award_year and (s.phase<>'draft' or public.is_moderator())));
drop policy if exists golden_crow_categories_moderator_manage on public.community_golden_crow_categories;
create policy golden_crow_categories_moderator_manage on public.community_golden_crow_categories for all to authenticated using(public.is_moderator()) with check(public.is_moderator());

drop policy if exists golden_crow_nominations_insert on public.community_golden_crow_nominations;
create policy golden_crow_nominations_insert on public.community_golden_crow_nominations for insert to authenticated with check(
 nominator_user_id=auth.uid() and nominee_user_id<>auth.uid() and status='pending'
 and exists(select 1 from public.community_golden_crow_seasons s where s.award_year=community_golden_crow_nominations.award_year and s.phase='nominations' and (s.nominations_open_at is null or s.nominations_open_at<=now()) and (s.nominations_close_at is null or s.nominations_close_at>=now()))
 and exists(select 1 from public.member_profiles p where p.user_id=nominee_user_id and p.is_private=false and p.profile_visibility='public')
);
drop policy if exists golden_crow_nominations_select on public.community_golden_crow_nominations;
create policy golden_crow_nominations_select on public.community_golden_crow_nominations for select to anon,authenticated using(status='approved' or nominator_user_id=auth.uid() or public.is_moderator());
drop policy if exists golden_crow_nominations_moderator_update on public.community_golden_crow_nominations;
create policy golden_crow_nominations_moderator_update on public.community_golden_crow_nominations for update to authenticated using(public.is_moderator()) with check(public.is_moderator());
drop policy if exists golden_crow_nominations_moderator_delete on public.community_golden_crow_nominations;
create policy golden_crow_nominations_moderator_delete on public.community_golden_crow_nominations for delete to authenticated using(public.is_moderator());

drop policy if exists golden_crow_judges_read_self on public.community_golden_crow_judges;
create policy golden_crow_judges_read_self on public.community_golden_crow_judges for select to authenticated using(user_id=auth.uid() or public.is_moderator());
drop policy if exists golden_crow_judges_moderator_manage on public.community_golden_crow_judges;
create policy golden_crow_judges_moderator_manage on public.community_golden_crow_judges for all to authenticated using(public.is_moderator()) with check(public.is_moderator());
drop policy if exists golden_crow_scores_read_self on public.community_golden_crow_judging_scores;
create policy golden_crow_scores_read_self on public.community_golden_crow_judging_scores for select to authenticated using(judge_user_id=auth.uid() or public.is_moderator());
drop policy if exists golden_crow_scores_moderator_manage on public.community_golden_crow_judging_scores;
create policy golden_crow_scores_moderator_manage on public.community_golden_crow_judging_scores for all to authenticated using(public.is_moderator()) with check(public.is_moderator());

drop policy if exists golden_crow_votes_insert on public.community_golden_crow_votes;
create policy golden_crow_votes_insert on public.community_golden_crow_votes for insert to authenticated with check(
 voter_user_id=auth.uid() and exists(select 1 from public.community_golden_crow_nominations n join public.community_golden_crow_seasons s using(award_year)
 where n.id=nomination_id and n.status='approved' and n.nominee_user_id<>auth.uid() and s.phase='voting'
 and (s.voting_open_at is null or s.voting_open_at<=now()) and (s.voting_close_at is null or s.voting_close_at>=now()))
);
drop policy if exists golden_crow_results_public on public.community_golden_crow_results;
create policy golden_crow_results_public on public.community_golden_crow_results for select to anon,authenticated using(is_published=true or public.is_moderator());

revoke all on public.community_golden_crow_votes,public.community_golden_crow_judges,public.community_golden_crow_judging_scores,public.community_golden_crow_results from public,anon,authenticated;
revoke all on public.community_golden_crow_seasons,public.community_golden_crow_categories,public.community_golden_crow_nominations from public,anon,authenticated;
grant select on public.community_golden_crow_seasons,public.community_golden_crow_categories to anon,authenticated;
grant insert(award_year,award_category,nominee_user_id,nominator_user_id,statement,status) on public.community_golden_crow_nominations to authenticated;
grant insert on public.community_golden_crow_votes to authenticated;
grant select on public.community_golden_crow_judges,public.community_golden_crow_judging_scores to authenticated;
grant select on public.community_golden_crow_results to anon,authenticated;
grant select on public.community_golden_crow_vote_totals,public.community_golden_crow_public_results,public.community_golden_crow_public_nominations to anon,authenticated;
grant select on public.community_golden_crow_my_nominations,public.community_golden_crow_moderation_queue to authenticated;
revoke all on function public.community_golden_crow_create_season(integer,text,text,timestamptz,timestamptz,timestamptz,timestamptz) from public,anon;
revoke all on function public.community_golden_crow_set_phase(integer,text) from public,anon;
revoke all on function public.community_golden_crow_review_nomination(uuid,text,text) from public,anon;
revoke all on function public.community_golden_crow_assign_judge(integer,uuid) from public,anon;
revoke all on function public.community_golden_crow_submit_judging_score(uuid,integer,text) from public,anon;
revoke all on function public.community_golden_crow_finalize_season(integer) from public,anon;
grant execute on function public.community_golden_crow_create_season(integer,text,text,timestamptz,timestamptz,timestamptz,timestamptz) to authenticated;
grant execute on function public.community_golden_crow_set_phase(integer,text) to authenticated;
grant execute on function public.community_golden_crow_review_nomination(uuid,text,text) to authenticated;
grant execute on function public.community_golden_crow_assign_judge(integer,uuid) to authenticated;
grant execute on function public.community_golden_crow_submit_judging_score(uuid,integer,text) to authenticated;
grant execute on function public.community_golden_crow_finalize_season(integer) to authenticated;
