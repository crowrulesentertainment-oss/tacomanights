-- Partner account analytics for Mission Control.
-- Aggregates verified organization accounts, directory engagement and marketplace activity.
create table if not exists public.tn_partner_analytics_events (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.community_organizations(id) on delete cascade,
  visitor_id uuid not null,
  event_type text not null check (event_type in ('directory_view','website_click','marketplace_listing_click')),
  page_path text not null default '/partner-portal.html',
  created_at timestamptz not null default now()
);
create index if not exists tn_partner_analytics_events_org_created_idx
  on public.tn_partner_analytics_events(organization_id, created_at desc);
create index if not exists tn_partner_analytics_events_created_idx
  on public.tn_partner_analytics_events(created_at desc);
alter table public.tn_partner_analytics_events enable row level security;
revoke all on public.tn_partner_analytics_events from public, anon, authenticated;

create or replace function public.tn_record_partner_analytics_event(
  p_organization_id uuid,
  p_event_type text,
  p_visitor_id uuid,
  p_page_path text default '/partner-portal.html'
)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if p_organization_id is null or p_visitor_id is null then
    raise exception 'Organization and visitor identifiers are required';
  end if;
  if p_event_type not in ('directory_view','website_click','marketplace_listing_click') then
    raise exception 'Unsupported partner analytics event';
  end if;
  if not exists (
    select 1 from public.community_organizations o
    where o.id = p_organization_id and o.verification_status = 'verified'
  ) then return; end if;
  if not exists (
    select 1 from public.tn_partner_analytics_events e
    where e.organization_id = p_organization_id and e.visitor_id = p_visitor_id
      and e.event_type = p_event_type and e.created_at > now() - interval '30 minutes'
  ) then
    insert into public.tn_partner_analytics_events(organization_id,visitor_id,event_type,page_path)
    values (p_organization_id,p_visitor_id,p_event_type,left(coalesce(nullif(p_page_path,''),'/'),240));
  end if;
end;
$$;
revoke all on function public.tn_record_partner_analytics_event(uuid,text,uuid,text) from public;
grant execute on function public.tn_record_partner_analytics_event(uuid,text,uuid,text) to anon, authenticated;

create or replace function public.tn_get_partner_analytics(p_days integer default 30)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_since timestamptz; v_chart_since date; v_result jsonb;
begin
  if auth.uid() is null or not coalesce(public.tn_is_staff(),false) then
    raise exception 'Production staff access required';
  end if;
  if p_days is null or p_days < 0 or p_days > 3650 then
    raise exception 'Reporting window must be between 1 and 3650 days, or 0 for all time';
  end if;
  v_since := case when p_days=0 then null else now()-make_interval(days=>p_days) end;
  v_chart_since := case when p_days=0 then current_date-29 else greatest(current_date-(p_days-1),current_date-89) end;

  with orgs as (
    select o.id,o.name,o.organization_type,o.verification_status,o.created_at
    from public.community_organizations o
  ),
  events as (
    select e.organization_id,
      count(*) filter(where e.event_type='directory_view')::integer directory_views,
      count(distinct e.visitor_id) filter(where e.event_type='directory_view')::integer unique_visitors,
      count(*) filter(where e.event_type='website_click')::integer website_clicks,
      count(*) filter(where e.event_type='marketplace_listing_click')::integer marketplace_listing_clicks,
      max(e.created_at) last_event
    from public.tn_partner_analytics_events e
    where v_since is null or e.created_at>=v_since
    group by e.organization_id
  ),
  inquiries as (
    select t.organization_id,count(*)::integer inquiries,max(t.created_at) last_inquiry
    from public.marketplace_message_threads t
    where v_since is null or t.created_at>=v_since
    group by t.organization_id
  ),
  listings as (
    select l.organization_id,
      count(*)::integer active_listings,
      max(l.created_at) last_listing
    from (
      select organization_id,status,created_at from public.volunteer_opportunities where is_published=true and status='open'
      union all
      select organization_id,status,created_at from public.regional_opportunities where status='published'
    ) l
    where v_since is null or l.created_at>=v_since
    group by l.organization_id
  ),
  members as (
    select m.organization_id,count(*) filter(where m.status='active')::integer member_count,
      max(m.joined_at) last_member
    from public.organization_members m
    group by m.organization_id
  ),
  activity as (
    select organization_id,max(at) last_activity
    from (
      select organization_id,created_at at from public.tn_partner_analytics_events where v_since is null or created_at>=v_since
      union all select organization_id,created_at from public.marketplace_message_threads where v_since is null or created_at>=v_since
      union all select organization_id,created_at from public.volunteer_opportunities where v_since is null or created_at>=v_since
      union all select organization_id,created_at from public.regional_opportunities where v_since is null or created_at>=v_since
      union all select organization_id,joined_at from public.organization_members where v_since is null or joined_at>=v_since
    ) a group by organization_id
  )
  select jsonb_build_object(
    'days',p_days,
    'summary',jsonb_build_object(
      'total_accounts',(select count(*) from orgs),
      'verified_accounts',(select count(*) from orgs where verification_status='verified'),
      'pending_accounts',(select count(*) from orgs where verification_status='pending'),
      'new_accounts',(select count(*) from orgs where v_since is null or created_at>=v_since),
      'active_accounts',(select count(*) from activity),
      'directory_views',(select coalesce(sum(directory_views),0) from events),
      'unique_visitors',(select coalesce(sum(unique_visitors),0) from events),
      'website_clicks',(select coalesce(sum(website_clicks),0) from events),
      'marketplace_listing_clicks',(select coalesce(sum(marketplace_listing_clicks),0) from events),
      'inquiries',(select coalesce(sum(inquiries),0) from inquiries),
      'active_listings',(select coalesce(sum(active_listings),0) from listings),
      'applications_pending',(select count(*) from public.tn_community_partner_applications where status in ('received','reviewing','needs_info') and (v_since is null or created_at>=v_since)),
      'applications_approved',(select count(*) from public.tn_community_partner_applications where status='approved' and (v_since is null or created_at>=v_since))
    ),
    'daily',coalesce((
      select jsonb_agg(jsonb_build_object('day',d.day::date::text,'views',coalesce(e.views,0),'clicks',coalesce(e.clicks,0),'inquiries',coalesce(q.inquiries,0)) order by d.day)
      from generate_series(v_chart_since,current_date,interval '1 day') as d(day)
      left join lateral (
        select count(*) filter(where event_type='directory_view')::integer views,
          count(*) filter(where event_type in ('website_click','marketplace_listing_click'))::integer clicks
        from public.tn_partner_analytics_events
        where created_at>=d.day::timestamptz and created_at<(d.day+interval '1 day')::timestamptz
      ) e on true
      left join lateral (
        select count(*)::integer inquiries from public.marketplace_message_threads
        where created_at>=d.day::timestamptz and created_at<(d.day+interval '1 day')::timestamptz
      ) q on true
    ),'[]'::jsonb),
    'partners',coalesce((
      select jsonb_agg(jsonb_build_object(
        'organization_id',p.id,'name',p.name,'organization_type',p.organization_type,
        'verification_status',p.verification_status,'created_at',p.created_at,
        'member_count',coalesce(m.member_count,0),'directory_views',coalesce(e.directory_views,0),
        'unique_visitors',coalesce(e.unique_visitors,0),'website_clicks',coalesce(e.website_clicks,0),
        'marketplace_listing_clicks',coalesce(e.marketplace_listing_clicks,0),
        'inquiries',coalesce(i.inquiries,0),'active_listings',coalesce(l.active_listings,0),
        'last_activity',a.last_activity
      ) order by (coalesce(e.directory_views,0)+coalesce(e.website_clicks,0)+coalesce(e.marketplace_listing_clicks,0)+coalesce(i.inquiries,0)+coalesce(l.active_listings,0)) desc,p.name)
      from orgs p
      left join events e on e.organization_id=p.id
      left join inquiries i on i.organization_id=p.id
      left join listings l on l.organization_id=p.id
      left join members m on m.organization_id=p.id
      left join activity a on a.organization_id=p.id
    ),'[]'::jsonb)
  ) into v_result;
  return v_result;
end;
$$;
revoke all on function public.tn_get_partner_analytics(integer) from public,anon;
grant execute on function public.tn_get_partner_analytics(integer) to authenticated;
