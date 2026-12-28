create or replace function public.community_golden_crow_review_nomination(
 p_nomination_id uuid,
 p_status text,
 p_note text default null
) returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
 v_year integer;
begin
 if auth.uid() is null or (not public.is_moderator() and not public.tn_is_admin()) then
  raise exception 'Awards administrator or moderator access required';
 end if;
 if p_status not in ('approved','rejected') then
  raise exception 'Choose approved or rejected';
 end if;
 select award_year into v_year
 from public.community_golden_crow_nominations
 where id=p_nomination_id
 for update;
 if not found then raise exception 'Nomination not found'; end if;
 if not exists(
  select 1 from public.community_golden_crow_seasons
  where award_year=v_year and phase='nominations'
 ) then raise exception 'Nominations are not open'; end if;
 update public.community_golden_crow_nominations
 set status=p_status,
     review_note=left(coalesce(p_note,''),1000),
     reviewed_by=auth.uid(),
     reviewed_at=now()
 where id=p_nomination_id;
end
$function$;
revoke all on function public.community_golden_crow_review_nomination(uuid,text,text) from public, anon;
grant execute on function public.community_golden_crow_review_nomination(uuid,text,text) to authenticated;
