drop policy if exists "Golden Crow categories are visible" on public.community_golden_crow_categories;
create policy "Golden Crow categories are visible" on public.community_golden_crow_categories for select to anon,authenticated using(
 exists(select 1 from public.community_golden_crow_seasons s where s.award_year=community_golden_crow_categories.award_year and (s.phase<>'draft' or public.crowrules_is_admin()))
);
drop policy if exists "Members nominate community members" on public.community_golden_crow_nominations;
create policy "Members nominate community members" on public.community_golden_crow_nominations for insert to authenticated with check(
 nominator_user_id=auth.uid() and nominee_user_id<>auth.uid() and status='pending'
 and exists(select 1 from public.community_golden_crow_seasons s where s.award_year=community_golden_crow_nominations.award_year and s.phase='nominations')
 and exists(select 1 from public.community_profiles p where (p.id=nominee_user_id or p.user_id=nominee_user_id) and p.is_public=true)
);