create or replace view public.community_golden_crow_vote_totals with (security_invoker=false) as
select nomination_id,count(*)::integer as vote_count
from public.community_golden_crow_votes
group by nomination_id;
grant select on public.community_golden_crow_vote_totals to anon,authenticated;