-- Attribute authenticated Tacoma Nights page views to members.
alter table public.tn_site_page_views
  add column if not exists member_id uuid references auth.users(id) on delete set null;
create index if not exists tn_site_page_views_member_viewed_idx
  on public.tn_site_page_views(member_id, viewed_at desc)
  where member_id is not null;

create or replace function public.tn_record_site_page_view(p_visitor_id uuid, p_page_path text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if p_visitor_id is null then raise exception 'Visitor ID is required'; end if;
  insert into public.tn_site_page_views(visitor_id,page_path,member_id)
  values(p_visitor_id,left(coalesce(nullif(p_page_path,''),'/'),240),auth.uid());
end;
$$;
revoke all on function public.tn_record_site_page_view(uuid,text) from public;
grant execute on function public.tn_record_site_page_view(uuid,text) to anon, authenticated;

create or replace function public.tn_get_page_analytics(p_days integer default 30)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_since timestamptz; v_result jsonb;
begin
  if auth.uid() is null or not coalesce(public.tn_is_staff(),false) then raise exception 'Production staff access required'; end if;
  if p_days is null or p_days < 0 or p_days > 3650 then raise exception 'Reporting window must be between 1 and 3650 days, or 0 for all time'; end if;
  v_since := case when p_days=0 then null else now()-make_interval(days=>p_days) end;
  select jsonb_build_object(
    'days',p_days,
    'page_views',(select count(*) from public.tn_site_page_views where v_since is null or viewed_at>=v_since),
    'unique_visitors',(select count(distinct visitor_id) from public.tn_site_page_views where v_since is null or viewed_at>=v_since),
    'pages',coalesce((select jsonb_agg(jsonb_build_object('page_path',p.page_path,'views',p.views,'unique_visitors',p.unique_visitors) order by p.views desc,p.page_path) from (select page_path,count(*)::integer views,count(distinct visitor_id)::integer unique_visitors from public.tn_site_page_views where v_since is null or viewed_at>=v_since group by page_path order by count(*) desc limit 30) p),'[]'::jsonb),
    'members',coalesce((select jsonb_agg(jsonb_build_object('member_id',m.member_id,'display_name',coalesce(nullif(mp.display_name,''),nullif(mp.username,''),'Tacoma Nights member'),'username',mp.username,'views',m.views,'unique_visitors',m.unique_visitors,'last_visit',m.last_visit) order by m.views desc,m.last_visit desc) from (select member_id,count(*)::integer views,count(distinct visitor_id)::integer unique_visitors,max(viewed_at) last_visit from public.tn_site_page_views where member_id is not null and (v_since is null or viewed_at>=v_since) group by member_id order by count(*) desc limit 50) m left join public.member_profiles mp on mp.user_id=m.member_id),'[]'::jsonb)
  ) into v_result;
  return v_result;
end;
$$;
revoke all on function public.tn_get_page_analytics(integer) from public,anon;
grant execute on function public.tn_get_page_analytics(integer) to authenticated;