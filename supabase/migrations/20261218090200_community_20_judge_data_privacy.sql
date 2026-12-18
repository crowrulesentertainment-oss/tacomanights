revoke all on public.community_golden_crow_judges from anon,public;
revoke all on public.community_golden_crow_judging_scores from anon,public;
grant select on public.community_golden_crow_judges,public.community_golden_crow_judging_scores to authenticated;
