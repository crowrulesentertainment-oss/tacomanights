-- Tacoma Nights Community 5.0: challenges, monthly awards, milestones, and seasons.
create table if not exists public.community_challenges (
 id uuid primary key default gen_random_uuid(),
 title text not null check (length(trim(title)) between 3 and 100),
 description text not null default '',
 metric text not null check (metric in ('reputation_points','published_posts','published_comments')),
 target_count integer not null check (target_count between 1 and 10000),
 starts_at timestamptz not null,
 ends_at timestamptz not null,
 points_reward integer not null default 0 check (points_reward between 0 and 100),
 status text not null default 'draft' check (status in ('draft','active','completed','cancelled')),
 created_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(),
 check (ends_at > starts_at)
);
create index if not exists community_challenges_active_idx on public.community_challenges(status,starts_at,ends_at);
alter table public.community_challenges enable row level security;
drop policy if exists "Public can view active community challenges" on public.community_challenges;
create policy "Public can view active community challenges" on public.community_challenges for select to anon, authenticated using (status='active' and starts_at <= now() and ends_at >= now());
drop policy if exists "Admins manage community challenges" on public.community_challenges;
create policy "Admins manage community challenges" on public.community_challenges for all to authenticated using (public.crowrules_is_admin()) with check (public.crowrules_is_admin());
grant select on public.community_challenges to anon, authenticated;
grant insert,update,delete on public.community_challenges to authenticated;

create or replace view public.community_challenge_progress with (security_invoker=true) as
select c.id as challenge_id,c.title,c.description,c.metric,c.target_count,c.points_reward,c.starts_at,c.ends_at,
 case c.metric
  when 'reputation_points' then coalesce((select sum(l.points)::integer from public.community_reputation_ledger l where l.user_id=auth.uid() and l.created_at between c.starts_at and c.ends_at),0)
  when 'published_posts' then (select count(*)::integer from public.community_posts p where p.author_id=auth.uid() and p.status='published' and p.is_published=true and p.created_at between c.starts_at and c.ends_at)
  when 'published_comments' then (select count(*)::integer from public.community_comments cm where cm.author_id=auth.uid() and cm.status='published' and cm.created_at between c.starts_at and c.ends_at)
  else 0
 end as progress
from public.community_challenges c
where c.status='active' and c.starts_at <= now() and c.ends_at >= now();
grant select on public.community_challenge_progress to authenticated;

create table if not exists public.community_monthly_awards (
 id uuid primary key default gen_random_uuid(),
 month_start date not null,
 user_id uuid not null references auth.users(id) on delete cascade,
 award_rank integer not null check (award_rank between 1 and 3),
 points integer not null default 0,
 awarded_at timestamptz not null default now(),
 unique(month_start,user_id),
 unique(month_start,award_rank)
);
alter table public.community_monthly_awards enable row level security;
drop policy if exists "Public can view monthly community awards" on public.community_monthly_awards;
create policy "Public can view monthly community awards" on public.community_monthly_awards for select to anon,authenticated using (true);
grant select on public.community_monthly_awards to anon,authenticated;

-- These views intentionally publish only aggregate scores for public profiles.
-- The source reputation ledger remains private and is not directly granted to the public.
create or replace view public.community_monthly_leaderboard with (security_invoker=false) as
select l.user_id,p.display_name,p.username,sum(l.points)::integer as points,count(*)::integer as contributions
from public.community_reputation_ledger l
join public.community_profiles p on p.id=l.user_id
where p.is_public=true and l.created_at >= date_trunc('month',now()) and l.created_at < date_trunc('month',now()) + interval '1 month'
group by l.user_id,p.display_name,p.username;
grant select on public.community_monthly_leaderboard to anon,authenticated;

create or replace view public.community_seasonal_leaderboard with (security_invoker=false) as
select l.user_id,p.display_name,p.username,
 date_trunc('quarter',l.created_at)::date as season_start,
 to_char(l.created_at,'YYYY')||' · Q'||extract(quarter from l.created_at)::text as season_label,
 sum(l.points)::integer as points,count(*)::integer as contributions
from public.community_reputation_ledger l
join public.community_profiles p on p.id=l.user_id
where p.is_public=true
group by l.user_id,p.display_name,p.username,date_trunc('quarter',l.created_at),to_char(l.created_at,'YYYY'),extract(quarter from l.created_at);
grant select on public.community_seasonal_leaderboard to anon,authenticated;

insert into public.community_achievements(code,title,description,icon)
values
 ('milestone-25','Community Regular','Reach 25 reputation points.','✦'),
 ('milestone-75','Neighborhood Guide','Reach 75 reputation points.','⌖'),
 ('milestone-200','Community Trailblazer','Reach 200 reputation points.','★'),
 ('milestone-500','Community Pillar','Reach 500 reputation points.','♛'),
 ('monthly-gold','Monthly Community Champion','Finish first in a monthly participation leaderboard.','🥇'),
 ('monthly-silver','Monthly Community Standout','Finish second in a monthly participation leaderboard.','🥈'),
 ('monthly-bronze','Monthly Community Contributor','Finish third in a monthly participation leaderboard.','🥉')
on conflict (code) do update set title=excluded.title,description=excluded.description,icon=excluded.icon;

create or replace function public.community_award_reputation_milestones()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
declare v_threshold integer; v_code text; v_achievement uuid; v_total integer;
begin
 select coalesce(sum(points),0)::integer into v_total from public.community_reputation_ledger where user_id=new.user_id;
 for v_threshold,v_code in select * from (values (25,'milestone-25'),(75,'milestone-75'),(200,'milestone-200'),(500,'milestone-500')) as t(threshold,code)
 loop
  if v_total >= v_threshold then
   select id into v_achievement from public.community_achievements where code=v_code;
   if v_achievement is not null then
    insert into public.community_member_achievements(user_id,achievement_id) values(new.user_id,v_achievement) on conflict do nothing;
   end if;
  end if;
 end loop;
 return new;
end $$;
drop trigger if exists community_reputation_milestones on public.community_reputation_ledger;
create trigger community_reputation_milestones after insert on public.community_reputation_ledger for each row execute function public.community_award_reputation_milestones();
revoke all on function public.community_award_reputation_milestones() from public,anon,authenticated;

create or replace function public.community_finalize_monthly_awards(p_month_start date)
returns integer language plpgsql security definer set search_path=public,pg_temp as $$
declare v_count integer:=0; v_award record; v_code text; v_achievement uuid;
begin
 if auth.uid() is null or not public.crowrules_is_admin() then raise exception 'Administrator access required'; end if;
 if p_month_start is null or p_month_start <> date_trunc('month',p_month_start)::date or p_month_start >= date_trunc('month',current_date)::date then
  raise exception 'Choose the first day of a completed month';
 end if;
 for v_award in
  select l.user_id,sum(l.points)::integer as points,row_number() over(order by sum(l.points) desc,l.user_id)::integer as award_rank
  from public.community_reputation_ledger l
  join public.community_profiles p on p.id=l.user_id and p.is_public=true
  where l.created_at >= p_month_start::timestamptz and l.created_at < (p_month_start + interval '1 month')::timestamptz
  group by l.user_id order by award_rank limit 3
 loop
  insert into public.community_monthly_awards(month_start,user_id,award_rank,points)
  values(p_month_start,v_award.user_id,v_award.award_rank,v_award.points)
  on conflict(month_start,user_id) do update set award_rank=excluded.award_rank,points=excluded.points,awarded_at=now();
  v_count:=v_count+1;
  v_code:=case v_award.award_rank when 1 then 'monthly-gold' when 2 then 'monthly-silver' else 'monthly-bronze' end;
  select id into v_achievement from public.community_achievements where code=v_code;
  if v_achievement is not null then
   insert into public.community_member_achievements(user_id,achievement_id) values(v_award.user_id,v_achievement) on conflict do nothing;
  end if;
 end loop;
 return v_count;
end $$;
revoke all on function public.community_finalize_monthly_awards(date) from public,anon;
grant execute on function public.community_finalize_monthly_awards(date) to authenticated;

insert into public.community_challenges(title,description,metric,target_count,points_reward,starts_at,ends_at,status)
values
 ('Neighborhood Voice','Start three published discussions that bring local topics to life.','published_posts',3,10,date_trunc('month',now()),date_trunc('month',now())+interval '1 month','active'),
 ('Keep the Conversation Going','Add five thoughtful published replies to community discussions.','published_comments',5,10,date_trunc('month',now()),date_trunc('month',now())+interval '1 month','active'),
 ('Community Momentum','Earn 20 reputation points through positive community participation.','reputation_points',20,15,date_trunc('month',now()),date_trunc('month',now())+interval '1 month','active')
on conflict do nothing;
