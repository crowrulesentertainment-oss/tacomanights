-- Private partner analytics: each authenticated organization manager can see only their own accounts.
grant select on public.tn_partner_analytics_events to authenticated;
drop policy if exists "Partner managers can read their own analytics events" on public.tn_partner_analytics_events;
create policy "Partner managers can read their own analytics events"
on public.tn_partner_analytics_events
for select
to authenticated
using (private.is_org_manager(organization_id));

create or replace function public.tn_get_my_partner_analytics(p_days integer default 30)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_since timestamptz;
  v_result jsonb;
begin
  if v_user is null then
    raise exception 'Please sign in to view partner analytics';
  end if;
  if p_days is null or p_days not in (7,30,90,365,0) then
    raise exception 'Choose a reporting period of 7, 30, 90, 365 days, or all time';
  end if;
  v_since := case when p_days=0 then null else now()-make_interval(days=>p_days) end;

  with my_orgs as (
    select distinct o.id,o.name,o.organization_type,o.verification_status,o.created_at,
      o.website_url,o.service_area,o.description
    from public.community_organizations o
    where o.created_by=v_user
       or exists (
         select 1 from public.organization_members m
         where m.organization_id=o.id and m.user_id=v_user
           and m.status='active' and m.role in ('owner','admin','coordinator')
       )
  ),
  events as (
    select e.organization_id,
      count(*) filter(where e.event_type='directory_view')::integer directory_views,
      count(distinct e.visitor_id) filter(where e.event_type='directory_view')::integer unique_visitors,
      count(*) filter(where e.event_type='website_click')::integer website_clicks,
      count(*) filter(where e.event_type='marketplace_listing_click')::integer listing_clicks
    from public.tn_partner_analytics_events e
    join my_orgs o on o.id=e.organization_id
    where v_since is null or e.created_at>=v_since
    group by e.organization_id
  ),
  inquiries as (
    select t.organization_id,count(*)::integer inquiry_count,
      count(*) filter(where t.status='open')::integer open_inquiries,
      max(t.created_at) last_inquiry
    from public.marketplace_message_threads t
    join my_orgs o on o.id=t.organization_id
    where v_since is null or t.created_at>=v_since
    group by t.organization_id
  ),
  message_stats as (
    select t.organization_id,
      count(m.id)::integer messages,
      count(m.id) filter(where m.sender_id<>v_user and m.read_at is null)::integer unread_messages
    from public.marketplace_message_threads t
    join my_orgs o on o.id=t.organization_id
    left join public.marketplace_messages m on m.thread_id=t.id
    where v_since is null or t.created_at>=v_since
    group by t.organization_id
  ),
  listings as (
    select l.organization_id,count(*)::integer active_listings
    from (
      select organization_id from public.volunteer_opportunities
      where is_published=true and status='open'
      union all
      select organization_id from public.regional_opportunities
      where status='published'
    ) l
    join my_orgs o on o.id=l.organization_id
    group by l.organization_id
  ),
  members as (
    select m.organization_id,count(*) filter(where m.status='active')::integer member_count
    from public.organization_members m
    join my_orgs o on o.id=m.organization_id
    group by m.organization_id
  ),
  daily as (
    select d.day::date as day,
      coalesce(e.views,0)::integer views,
      coalesce(e.clicks,0)::integer clicks,
      coalesce(q.inquiries,0)::integer inquiries
    from generate_series(
      case when p_days=0 then current_date-29 else greatest(current_date-(p_days-1),current_date-89) end,
      current_date,interval '1 day'
    ) d(day)
    left join lateral (
      select count(*) filter(where e.event_type='directory_view') views,
        count(*) filter(where e.event_type in ('website_click','marketplace_listing_click')) clicks
      from public.tn_partner_analytics_events e
      join my_orgs o on o.id=e.organization_id
      where e.created_at>=d.day::date::timestamptz
        and e.created_at<(d.day::date+1)::timestamptz
    ) e on true
    left join lateral (
      select count(*) inquiries
      from public.marketplace_message_threads t
      join my_orgs o on o.id=t.organization_id
      where t.created_at>=d.day::date::timestamptz
        and t.created_at<(d.day::date+1)::timestamptz
    ) q on true
  )
  select jsonb_build_object(
    'days',p_days,
    'summary',jsonb_build_object(
      'organization_count',(select count(*) from my_orgs),
      'verified_organizations',(select count(*) from my_orgs where verification_status='verified'),
      'directory_views',(select coalesce(sum(directory_views),0) from events),
      'unique_visitors',(select coalesce(sum(unique_visitors),0) from events),
      'website_clicks',(select coalesce(sum(website_clicks),0) from events),
      'marketplace_clicks',(select coalesce(sum(listing_clicks),0) from events),
      'inquiries',(select coalesce(sum(inquiry_count),0) from inquiries),
      'open_inquiries',(select coalesce(sum(open_inquiries),0) from inquiries),
      'unread_messages',(select coalesce(sum(unread_messages),0) from message_stats),
      'messages',(select coalesce(sum(messages),0) from message_stats),
      'active_listings',(select coalesce(sum(active_listings),0) from listings),
      'organization_users',(select coalesce(sum(member_count),0) from members)
    ),
    'daily',coalesce((
      select jsonb_agg(jsonb_build_object('day',day::text,'views',views,'clicks',clicks,'inquiries',inquiries) order by day)
      from daily
    ),'[]'::jsonb),
    'organizations',coalesce((
      select jsonb_agg(jsonb_build_object(
        'id',o.id,'name',o.name,'organization_type',o.organization_type,
        'verification_status',o.verification_status,'created_at',o.created_at,
        'website_url',o.website_url,'service_area',o.service_area,'description',o.description,
        'directory_views',coalesce(e.directory_views,0),'unique_visitors',coalesce(e.unique_visitors,0),
        'website_clicks',coalesce(e.website_clicks,0),'marketplace_clicks',coalesce(e.listing_clicks,0),
        'inquiries',coalesce(i.inquiry_count,0),'open_inquiries',coalesce(i.open_inquiries,0),
        'unread_messages',coalesce(m.unread_messages,0),'messages',coalesce(m.messages,0),
        'active_listings',coalesce(l.active_listings,0),'organization_users',coalesce(u.member_count,0),
        'last_inquiry',i.last_inquiry
      ) order by o.name)
      from my_orgs o
      left join events e on e.organization_id=o.id
      left join inquiries i on i.organization_id=o.id
      left join message_stats m on m.organization_id=o.id
      left join listings l on l.organization_id=o.id
      left join members u on u.organization_id=o.id
    ),'[]'::jsonb),
    'recent_inquiries',coalesce((
      select jsonb_agg(jsonb_build_object(
        'organization_name',o.name,'thread_id',t.id,'context_title',t.context_title,
        'context_type',t.context_type,'status',t.status,'created_at',t.created_at,
        'message_count',coalesce(mc.message_count,0),
        'unread_messages',coalesce(mc.unread_messages,0)
      ) order by t.created_at desc)
      from (
        select t.* from public.marketplace_message_threads t
        join my_orgs o on o.id=t.organization_id
        where v_since is null or t.created_at>=v_since
        order by t.created_at desc limit 12
      ) t
      join my_orgs o on o.id=t.organization_id
      left join lateral (
        select count(*)::integer message_count,
          count(*) filter(where sender_id<>v_user and read_at is null)::integer unread_messages
        from public.marketplace_messages where thread_id=t.id
      ) mc on true
    ),'[]'::jsonb)
  ) into v_result;
  return v_result;
end;
$$;
revoke all on function public.tn_get_my_partner_analytics(integer) from public,anon;
grant execute on function public.tn_get_my_partner_analytics(integer) to authenticated;

-- Ensure the verified organization creator is always represented as its owner.
-- This keeps organization-scoped analytics and marketplace access tied to membership rows.
create or replace function private.assign_organization_creator_owner()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.organization_members(organization_id,user_id,role,status,joined_at)
  values (new.id,new.created_by,'owner','active',now())
  on conflict (organization_id,user_id) do nothing;
  return new;
end;
$$;
revoke all on function private.assign_organization_creator_owner() from public,anon,authenticated;
drop trigger if exists community_organization_assign_creator_owner on public.community_organizations;
create trigger community_organization_assign_creator_owner
after insert on public.community_organizations
for each row execute function private.assign_organization_creator_owner();
