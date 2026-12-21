-- Golden Crow Awards: restore Main Administrator authorization.
-- The older 20261218091000 migration reintroduced is_moderator() checks after
-- the administrator-only awards center was installed. This migration is additive
-- and keeps existing awards data intact.

create or replace function public.community_golden_crow_set_phase(p_year integer,p_phase text)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare v_phase text;
begin
 if auth.uid() is null or not public.tn_is_admin() then raise exception 'Administrator access required'; end if;
 if p_phase not in('draft','nominations','judging','voting','closed') then raise exception 'Invalid award phase'; end if;
 select phase into v_phase from public.community_golden_crow_seasons where award_year=p_year for update;
 if not found then raise exception 'Award season not found'; end if;
 if v_phase='archived' then raise exception 'Archived seasons cannot be reopened'; end if;
 if p_phase in('judging','voting') and not exists(select 1 from public.community_golden_crow_nominations where award_year=p_year and status='approved') then raise exception 'Approve nominations before advancing'; end if;
 update public.community_golden_crow_seasons set phase=p_phase,updated_at=now() where award_year=p_year;
end $$;

create or replace function public.community_golden_crow_assign_judge(p_year integer,p_user_id uuid)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if auth.uid() is null or not public.tn_is_admin() then raise exception 'Administrator access required'; end if;
 if not exists(select 1 from public.community_golden_crow_seasons where award_year=p_year and phase in('nominations','judging','voting')) then raise exception 'Open award season required'; end if;
 if p_user_id is null or p_user_id=auth.uid() then raise exception 'Choose another judge account'; end if;
 insert into public.community_golden_crow_judges(award_year,user_id,assigned_by) values(p_year,p_user_id,auth.uid()) on conflict do nothing;
end $$;

create or replace function public.community_golden_crow_submit_judging_score(p_nomination_id uuid,p_score integer,p_rationale text)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare v_year integer; v_phase text;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 select n.award_year,s.phase into v_year,v_phase
 from public.community_golden_crow_nominations n join public.community_golden_crow_seasons s using(award_year)
 where n.id=p_nomination_id and n.status='approved' and n.nominee_user_id<>auth.uid() and n.nominator_user_id<>auth.uid();
 if not found or v_phase not in('judging','voting') then raise exception 'Nomination is not open for judging'; end if;
 if not exists(select 1 from public.community_golden_crow_judges j where j.award_year=v_year and j.user_id=auth.uid())
    and not public.tn_is_admin() then raise exception 'Assigned judge access required'; end if;
 if p_score not between 1 and 10 or char_length(btrim(p_rationale)) not between 20 and 1000 then
   raise exception 'Provide a score from 1 to 10 and a 20–1000 character rationale';
 end if;
 insert into public.community_golden_crow_judging_scores(nomination_id,judge_user_id,score,rationale)
 values(p_nomination_id,auth.uid(),p_score,btrim(p_rationale))
 on conflict(nomination_id,judge_user_id) do update set score=excluded.score,rationale=excluded.rationale,updated_at=now();
end $$;

create or replace function public.community_golden_crow_finalize_season(p_year integer)
returns integer language plpgsql security definer set search_path=public,pg_temp as $$
declare v_count integer;
begin
 if auth.uid() is null or not public.tn_is_admin() then raise exception 'Administrator access required'; end if;
 if not exists(select 1 from public.community_golden_crow_seasons where award_year=p_year and phase='closed') then
   raise exception 'Set the season phase to closed before finalizing';
 end if;
 delete from public.community_golden_crow_results where award_year=p_year;
 insert into public.community_golden_crow_results(award_year,category_id,nomination_id,final_rank,vote_count,judge_average,final_score,is_published,announced_at)
 with scores as (
  select n.id,n.award_year,n.award_category,c.id category_id,coalesce(v.vote_count,0)::integer vote_count,
   coalesce(j.judge_average,5)::numeric(4,2) judge_average,
   coalesce(v.vote_count::numeric/nullif(max(v.vote_count) over(partition by n.award_category),0),0)*0.5+
   coalesce(j.judge_average,5)/10.0*0.5 final_score
  from public.community_golden_crow_nominations n
  join public.community_golden_crow_categories c on c.award_year=n.award_year and c.category_key=n.award_category
  left join public.community_golden_crow_vote_totals v on v.nomination_id=n.id
  left join(select nomination_id,avg(score)::numeric(4,2) judge_average from public.community_golden_crow_judging_scores group by nomination_id) j on j.nomination_id=n.id
  where n.award_year=p_year and n.status='approved'
 ), ranked as (
  select *,row_number() over(partition by award_category order by final_score desc,vote_count desc,judge_average desc,id) rank from scores
 )
 select award_year,category_id,id,rank,vote_count,judge_average,final_score,true,now() from ranked where rank<=3;
 get diagnostics v_count=row_count;
 update public.community_golden_crow_seasons set phase='archived',finalized_at=now(),updated_at=now() where award_year=p_year;
 return v_count;
end $$;

alter table public.community_golden_crow_seasons enable row level security;
alter table public.community_golden_crow_categories enable row level security;
alter table public.community_golden_crow_nominations enable row level security;
alter table public.community_golden_crow_judges enable row level security;
alter table public.community_golden_crow_judging_scores enable row level security;
alter table public.community_golden_crow_results enable row level security;

drop policy if exists golden_crow_seasons_moderator_manage on public.community_golden_crow_seasons;
drop policy if exists "Golden Crow admins manage seasons" on public.community_golden_crow_seasons;
create policy golden_crow_admin_manage_seasons on public.community_golden_crow_seasons
 for all to authenticated using(public.tn_is_admin()) with check(public.tn_is_admin());

drop policy if exists golden_crow_categories_moderator_manage on public.community_golden_crow_categories;
drop policy if exists "Golden Crow admins manage categories" on public.community_golden_crow_categories;
create policy golden_crow_admin_manage_categories on public.community_golden_crow_categories
 for all to authenticated using(public.tn_is_admin()) with check(public.tn_is_admin());

drop policy if exists golden_crow_nominations_moderator_update on public.community_golden_crow_nominations;
create policy golden_crow_admin_review_nominations on public.community_golden_crow_nominations
 for update to authenticated using(public.tn_is_admin()) with check(public.tn_is_admin());

drop policy if exists golden_crow_nominations_moderator_delete on public.community_golden_crow_nominations;
create policy golden_crow_admin_delete_nominations on public.community_golden_crow_nominations
 for delete to authenticated using(public.tn_is_admin());

drop policy if exists golden_crow_judges_moderator_manage on public.community_golden_crow_judges;
drop policy if exists "Admins manage judge assignments" on public.community_golden_crow_judges;
create policy golden_crow_admin_manage_judges on public.community_golden_crow_judges
 for all to authenticated using(public.tn_is_admin()) with check(public.tn_is_admin());

drop policy if exists golden_crow_scores_moderator_manage on public.community_golden_crow_judging_scores;
create policy golden_crow_admin_manage_scores on public.community_golden_crow_judging_scores
 for all to authenticated using(public.tn_is_admin()) with check(public.tn_is_admin());

drop policy if exists golden_crow_results_public on public.community_golden_crow_results;
drop policy if exists "Admins read award results" on public.community_golden_crow_results;
drop policy if exists "Published award results are public" on public.community_golden_crow_results;
create policy golden_crow_admin_or_published_results on public.community_golden_crow_results
 for select to anon,authenticated using(is_published=true or (auth.uid() is not null and public.tn_is_admin()));

revoke all on function public.community_golden_crow_set_phase(integer,text) from public,anon;
revoke all on function public.community_golden_crow_assign_judge(integer,uuid) from public,anon;
revoke all on function public.community_golden_crow_submit_judging_score(uuid,integer,text) from public,anon;
revoke all on function public.community_golden_crow_finalize_season(integer) from public,anon;
grant execute on function public.community_golden_crow_set_phase(integer,text) to authenticated;
grant execute on function public.community_golden_crow_assign_judge(integer,uuid) to authenticated;
grant execute on function public.community_golden_crow_submit_judging_score(uuid,integer,text) to authenticated;
grant execute on function public.community_golden_crow_finalize_season(integer) to authenticated;


-- Main Administrators must be able to read pending and rejected nominations in Mission Control.
drop policy if exists golden_crow_admin_read_all_nominations on public.community_golden_crow_nominations;
create policy golden_crow_admin_read_all_nominations on public.community_golden_crow_nominations
 for select to authenticated using(public.tn_is_admin());
