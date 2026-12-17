-- Tacoma Nights Community 6.0: teams, team challenges, contribution streaks, Golden Crow honors.
create table if not exists public.community_teams (
 id uuid primary key default gen_random_uuid(),
 name text not null check(length(trim(name)) between 3 and 48),
 description text not null default '',
 owner_id uuid not null references auth.users(id) on delete cascade,
 created_at timestamptz not null default now(),
 is_open boolean not null default true
);
create unique index if not exists community_teams_name_lower_idx on public.community_teams(lower(name));
create table if not exists public.community_team_members (
 team_id uuid not null references public.community_teams(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 member_role text not null default 'member' check(member_role in ('owner','member')),
 joined_at timestamptz not null default now(),
 primary key(team_id,user_id)
);
create index if not exists community_team_members_user_idx on public.community_team_members(user_id);
alter table public.community_teams enable row level security;
alter table public.community_team_members enable row level security;
drop policy if exists "Teams are publicly readable" on public.community_teams;
create policy "Teams are publicly readable" on public.community_teams for select to anon,authenticated using(true);
drop policy if exists "Authenticated members create teams" on public.community_teams;
create policy "Authenticated members create teams" on public.community_teams for insert to authenticated with check(owner_id=auth.uid());
drop policy if exists "Owners and admins update teams" on public.community_teams;
create policy "Owners and admins update teams" on public.community_teams for update to authenticated using(owner_id=auth.uid() or public.crowrules_is_admin()) with check(owner_id=auth.uid() or public.crowrules_is_admin());
drop policy if exists "Owners and admins delete teams" on public.community_teams;
create policy "Owners and admins delete teams" on public.community_teams for delete to authenticated using(owner_id=auth.uid() or public.crowrules_is_admin());
drop policy if exists "Team memberships readable to authenticated" on public.community_team_members;
create policy "Team memberships readable to authenticated" on public.community_team_members for select to authenticated using(true);
drop policy if exists "Members join teams as themselves" on public.community_team_members;
create policy "Members join teams as themselves" on public.community_team_members for insert to authenticated with check(user_id=auth.uid() and exists(select 1 from public.community_teams t where t.id=team_id and t.is_open=true));
drop policy if exists "Members or owners remove memberships" on public.community_team_members;
create policy "Members or owners remove memberships" on public.community_team_members for delete to authenticated using(user_id=auth.uid() or exists(select 1 from public.community_teams t where t.id=team_id and t.owner_id=auth.uid()) or public.crowrules_is_admin());
grant select on public.community_teams to anon,authenticated;
grant insert,update,delete on public.community_teams to authenticated;
grant select,insert,delete on public.community_team_members to authenticated;

create or replace function public.community_add_team_owner()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
begin insert into public.community_team_members(team_id,user_id,member_role) values(new.id,new.owner_id,'owner') on conflict do nothing; return new; end $$;
drop trigger if exists community_team_owner_membership on public.community_teams;
create trigger community_team_owner_membership after insert on public.community_teams for each row execute function public.community_add_team_owner();
revoke all on function public.community_add_team_owner() from public,anon,authenticated;

create or replace view public.community_team_leaderboard with (security_invoker=false) as
select t.id as team_id,t.name,t.description,count(distinct m.user_id)::integer as member_count,coalesce(sum(l.points),0)::integer as points
from public.community_teams t left join public.community_team_members m on m.team_id=t.id left join public.community_reputation_ledger l on l.user_id=m.user_id
group by t.id,t.name,t.description;
grant select on public.community_team_leaderboard to anon,authenticated;

create table if not exists public.community_team_challenges (
 id uuid primary key default gen_random_uuid(),title text not null check(length(trim(title)) between 3 and 100),
 description text not null default '',target_points integer not null check(target_points between 1 and 100000),
 starts_at timestamptz not null,ends_at timestamptz not null,
 status text not null default 'draft' check(status in ('draft','active','completed','cancelled')),
 created_at timestamptz not null default now(),check(ends_at>starts_at)
);
alter table public.community_team_challenges enable row level security;
drop policy if exists "Active team challenges are public" on public.community_team_challenges;
create policy "Active team challenges are public" on public.community_team_challenges for select to anon,authenticated using(status='active' and starts_at<=now() and ends_at>=now());
drop policy if exists "Admins manage team challenges" on public.community_team_challenges;
create policy "Admins manage team challenges" on public.community_team_challenges for all to authenticated using(public.crowrules_is_admin()) with check(public.crowrules_is_admin());
grant select on public.community_team_challenges to anon,authenticated;
grant insert,update,delete on public.community_team_challenges to authenticated;

create or replace view public.community_team_challenge_progress with (security_invoker=false) as
select c.id as challenge_id,c.title,c.description,c.target_points,c.starts_at,c.ends_at,t.id as team_id,t.name as team_name,coalesce(sum(l.points),0)::integer as progress
from public.community_team_challenges c cross join public.community_teams t
left join public.community_team_members m on m.team_id=t.id
left join public.community_reputation_ledger l on l.user_id=m.user_id and l.created_at between c.starts_at and c.ends_at
where c.status='active' and c.starts_at<=now() and c.ends_at>=now()
group by c.id,c.title,c.description,c.target_points,c.starts_at,c.ends_at,t.id,t.name;
grant select on public.community_team_challenge_progress to anon,authenticated;

create or replace view public.community_my_contribution_streak with (security_invoker=true) as
with activity_days as (select distinct created_at::date as activity_date from public.community_reputation_ledger where user_id=auth.uid()),
groups as (select activity_date,activity_date-(row_number() over(order by activity_date))::integer as grp from activity_days),
streaks as (select max(activity_date) as last_active,max(activity_date)-min(activity_date)+1 as streak_days from groups group by grp)
select coalesce((select streak_days from streaks where last_active>=current_date-1 order by last_active desc limit 1),0)::integer as current_streak,
coalesce((select max(streak_days) from streaks),0)::integer as best_streak,(select max(last_active) from streaks) as last_active;
grant select on public.community_my_contribution_streak to authenticated;

create table if not exists public.community_golden_crow_awards (
 id uuid primary key default gen_random_uuid(),award_year integer not null check(award_year between 2020 and 2200),
 user_id uuid not null references auth.users(id) on delete cascade,
 award_category text not null check(award_category in ('community_leader','conversation_starter','helpful_neighbor')),
 award_rank integer not null default 1 check(award_rank=1),points integer not null default 0,awarded_at timestamptz not null default now(),
 unique(award_year,award_category),unique(award_year,user_id,award_category)
);
alter table public.community_golden_crow_awards enable row level security;
drop policy if exists "Golden Crow awards are public" on public.community_golden_crow_awards;
create policy "Golden Crow awards are public" on public.community_golden_crow_awards for select to anon,authenticated using(true);
grant select on public.community_golden_crow_awards to anon,authenticated;

create or replace function public.community_finalize_golden_crow_awards(p_year integer)
returns integer language plpgsql security definer set search_path=public,pg_temp as $$
declare v_cat text; v_user uuid; v_points integer; v_total integer:=0;
begin
 if auth.uid() is null or not public.crowrules_is_admin() then raise exception 'Administrator access required'; end if;
 if p_year is null or p_year>=extract(year from current_date)::integer or p_year<2020 then raise exception 'Choose a completed award year'; end if;
 for v_cat in select unnest(array['community_leader','conversation_starter','helpful_neighbor']) loop
  if v_cat='community_leader' then
   select l.user_id,sum(l.points)::integer into v_user,v_points from public.community_reputation_ledger l join public.community_profiles p on p.id=l.user_id and p.is_public=true where l.created_at>=make_date(p_year,1,1)::timestamptz and l.created_at<make_date(p_year+1,1,1)::timestamptz group by l.user_id order by sum(l.points) desc,l.user_id limit 1;
  elsif v_cat='conversation_starter' then
   select p.author_id,count(*)::integer into v_user,v_points from public.community_posts p join public.community_profiles cp on cp.id=p.author_id and cp.is_public=true where p.status='published' and p.is_published=true and p.created_at>=make_date(p_year,1,1)::timestamptz and p.created_at<make_date(p_year+1,1,1)::timestamptz group by p.author_id order by count(*) desc,p.author_id limit 1;
  else
   select c.author_id,count(*)::integer into v_user,v_points from public.community_comments c join public.community_profiles cp on cp.id=c.author_id and cp.is_public=true where c.status='published' and c.created_at>=make_date(p_year,1,1)::timestamptz and c.created_at<make_date(p_year+1,1,1)::timestamptz group by c.author_id order by count(*) desc,c.author_id limit 1;
  end if;
  if v_user is not null then
   insert into public.community_golden_crow_awards(award_year,user_id,award_category,points) values(p_year,v_user,v_cat,v_points)
   on conflict(award_year,award_category) do update set user_id=excluded.user_id,points=excluded.points,awarded_at=now();
   v_total:=v_total+1;
  end if;
  v_user:=null;v_points:=null;
 end loop;
 return v_total;
end $$;
revoke all on function public.community_finalize_golden_crow_awards(integer) from public,anon;
grant execute on function public.community_finalize_golden_crow_awards(integer) to authenticated;

insert into public.community_team_challenges(title,description,target_points,starts_at,ends_at,status)
values('Teamwork Takes Flight','Work together across your team to earn 250 reputation points. Every positive contribution counts.','250',now(),now()+interval '30 days','active');
