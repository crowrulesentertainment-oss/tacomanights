-- Allow only the Main Administrator to permanently remove a Golden Crow season.
-- Related season data is removed by the existing ON DELETE CASCADE constraints.
-- Editorial content is retained and detached from the deleted season (ON DELETE SET NULL).
create or replace function public.community_golden_crow_delete_season(p_year integer)
returns void
language plpgsql
security definer
set search_path=''
as $$
begin
 if auth.uid() is null or not public.tn_is_admin() then
  raise exception 'Main Administrator access required';
 end if;
 if p_year is null then raise exception 'Choose a season to delete'; end if;
 if not exists(select 1 from public.community_golden_crow_seasons where award_year=p_year) then
  raise exception 'Awards season not found';
 end if;
 delete from public.community_golden_crow_seasons where award_year=p_year;
end;
$$;
revoke all on function public.community_golden_crow_delete_season(integer) from public,anon;
grant execute on function public.community_golden_crow_delete_season(integer) to authenticated;
