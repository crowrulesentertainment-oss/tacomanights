-- Tacoma Nights invitation visitor-source attribution.
-- Apply to the primary Tacoma Nights Supabase project (tmcdmxolvsawgfnqirmy).
-- Stores source labels and referring hostnames only, never full referrer URLs or personal data.

alter table public.tn_invite_page_views
  add column if not exists source_label text,
  add column if not exists channel text,
  add column if not exists medium text,
  add column if not exists campaign text,
  add column if not exists referrer_domain text;

create index if not exists tn_invite_page_views_source_date_idx
  on public.tn_invite_page_views(source_label, visited_at desc);

create or replace function public.tn_track_invite_attribution(
  p_visitor_id uuid,
  p_source_label text,
  p_channel text,
  p_medium text default null,
  p_campaign text default null,
  p_referrer_domain text default null
)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if p_visitor_id is null then raise exception 'Visitor ID is required'; end if;
  insert into public.tn_invite_page_views(
    visitor_id, source_label, channel, medium, campaign, referrer_domain
  ) values (
    p_visitor_id,
    left(coalesce(nullif(trim(p_source_label),''),'unknown'),80),
    left(coalesce(nullif(trim(p_channel),''),'other'),80),
    left(nullif(trim(p_medium),''),80),
    left(nullif(trim(p_campaign),''),120),
    left(nullif(trim(p_referrer_domain),''),180)
  );
end;
$$;
revoke all on function public.tn_track_invite_attribution(uuid,text,text,text,text,text) from public;
grant execute on function public.tn_track_invite_attribution(uuid,text,text,text,text,text) to anon, authenticated;

create or replace function public.tn_get_invite_source_breakdown(p_days integer default 30)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_since timestamptz;
  v_result jsonb;
begin
  if auth.uid() is null or not coalesce(public.tn_is_staff(), false) then
    raise exception 'Production staff access required';
  end if;
  if p_days is not null and (p_days < 0 or p_days > 3650) then
    raise exception 'Reporting window must be between 0 and 3650 days';
  end if;
  v_since := case when coalesce(p_days,0)=0 then null else now() - make_interval(days => p_days) end;

  select coalesce(jsonb_agg(jsonb_build_object(
    'source_label',q.source_label,
    'channel',q.channel,
    'medium',q.medium,
    'campaign',q.campaign,
    'referrer_domain',q.referrer_domain,
    'visitors',q.visitors,
    'page_views',q.page_views
  ) order by q.visitors desc,q.page_views desc),'[]'::jsonb)
  into v_result
  from (
    select
      coalesce(nullif(source_label,''),'Unknown') as source_label,
      coalesce(nullif(channel,''),'other') as channel,
      medium,
      campaign,
      referrer_domain,
      count(distinct visitor_id)::integer as visitors,
      count(*)::integer as page_views
    from public.tn_invite_page_views
    where v_since is null or visited_at >= v_since
    group by 1,2,3,4,5
    order by count(distinct visitor_id) desc,count(*) desc
    limit 50
  ) q;
  return v_result;
end;
$$;
revoke all on function public.tn_get_invite_source_breakdown(integer) from public, anon;
grant execute on function public.tn_get_invite_source_breakdown(integer) to authenticated;
