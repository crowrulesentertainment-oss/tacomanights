create or replace function public.community_golden_crow_create_season(
 p_year integer,p_title text,p_description text default '',
 p_nominations_open timestamptz default null,p_nominations_close timestamptz default null,
 p_voting_open timestamptz default null,p_voting_close timestamptz default null
) returns integer language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or not public.tn_is_admin() then raise exception 'Main Administrator access required'; end if;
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
revoke all on function public.community_golden_crow_create_season(integer,text,text,timestamptz,timestamptz,timestamptz,timestamptz) from public,anon;
grant execute on function public.community_golden_crow_create_season(integer,text,text,timestamptz,timestamptz,timestamptz,timestamptz) to authenticated;