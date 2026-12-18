create or replace function public.community_golden_crow_finalize_season(p_year integer)
returns integer language plpgsql security definer set search_path=public,pg_temp as $$
declare v_count integer;
begin
 if auth.uid() is null or not public.crowrules_is_admin() then raise exception 'Administrator access required'; end if;
 if not exists(select 1 from public.community_golden_crow_seasons where award_year=p_year and phase='closed') then raise exception 'Set the season phase to closed before finalizing'; end if;
 delete from public.community_golden_crow_results where award_year=p_year;
 insert into public.community_golden_crow_results(award_year,category_id,nomination_id,final_rank,vote_count,judge_average,final_score,is_published,announced_at)
 with scores as (
  select n.id,n.award_year,n.award_category,c.id as category_id,
   coalesce(v.vote_count,0)::integer as vote_count,
   coalesce(j.judge_average,5)::numeric(4,2) as judge_average,
   coalesce(v.vote_count::numeric/nullif(max(v.vote_count) over(partition by n.award_category),0),0)*0.5+
   coalesce(j.judge_average,5)/10.0*0.5 as final_score
  from public.community_golden_crow_nominations n
  join public.community_golden_crow_categories c on c.award_year=n.award_year and c.category_key=n.award_category
  left join public.community_golden_crow_vote_totals v on v.nomination_id=n.id
  left join (select nomination_id,avg(score)::numeric(4,2) as judge_average from public.community_golden_crow_judging_scores group by nomination_id) j on j.nomination_id=n.id
  where n.award_year=p_year and n.status='approved'
 ), ranked as (
  select *,row_number() over(partition by award_category order by final_score desc,vote_count desc,judge_average desc,id) as rank from scores
 )
 select award_year,category_id,id,rank,vote_count,judge_average,final_score,true,now() from ranked where rank<=3;
 get diagnostics v_count=row_count;
 update public.community_golden_crow_seasons set phase='archived',finalized_at=now(),updated_at=now() where award_year=p_year;
 return v_count;
end $$;
revoke all on function public.community_golden_crow_finalize_season(integer) from public,anon;
grant execute on function public.community_golden_crow_finalize_season(integer) to authenticated;