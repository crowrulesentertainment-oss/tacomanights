create or replace function private.rollup_tn_partner_analytics_daily() returns integer language plpgsql security definer set search_path='' as $$
declare v_rows integer:=0;
begin
 insert into public.tn_partner_analytics_daily(organization_id,activity_date,target_type,target_id,event_type,referrer_host,event_count,unique_sessions,updated_at)
 select x.organization_id,x.activity_date,x.target_type,x.target_id,x.event_type,x.referrer_host,x.event_count,x.unique_sessions,now()
 from (
  select e.organization_id,(e.occurred_at at time zone 'America/Los_Angeles')::date activity_date,e.target_type,e.target_id,e.event_type,'__all__'::text referrer_host,count(*)::bigint event_count,count(distinct e.session_id)::bigint unique_sessions
  from public.tn_partner_analytics_events e where e.occurred_at>=now()-interval '8 days'
  group by e.organization_id,(e.occurred_at at time zone 'America/Los_Angeles')::date,e.target_type,e.target_id,e.event_type
  union all
  select e.organization_id,(e.occurred_at at time zone 'America/Los_Angeles')::date,e.target_type,e.target_id,e.event_type,e.referrer_host,count(*)::bigint,count(distinct e.session_id)::bigint
  from public.tn_partner_analytics_events e where e.occurred_at>=now()-interval '8 days' and e.referrer_host<>''
  group by e.organization_id,(e.occurred_at at time zone 'America/Los_Angeles')::date,e.target_type,e.target_id,e.event_type,e.referrer_host
 ) x on conflict(organization_id,activity_date,target_type,target_id,event_type,referrer_host)
 do update set event_count=excluded.event_count,unique_sessions=excluded.unique_sessions,updated_at=now();
 get diagnostics v_rows=row_count;
 delete from public.tn_partner_analytics_events where occurred_at<now()-interval '90 days';
 return v_rows;
end;$$;
create or replace function private.generate_tn_partner_monthly_impact_reports() returns integer language plpgsql security definer set search_path='' as $$
declare
 v_org record;v_start date:=(date_trunc('month',(now() at time zone 'America/Los_Angeles'))::date-interval '1 month')::date;
 v_end date:=(date_trunc('month',(now() at time zone 'America/Los_Angeles'))::date-interval '1 day')::date;
 v_prev_start date;v_prev_end date;v_metrics jsonb;v_report_id uuid;v_created integer:=0;
 v_profile_views bigint;v_profile_sessions bigint;v_spotlight_views bigint;v_event_views bigint;v_event_clicks bigint;v_appearance_views bigint;v_appearance_clicks bigint;v_prev_profile_views bigint;v_prev_event_views bigint;
begin
 v_prev_start:=(v_start-interval '1 month')::date;v_prev_end:=(v_start-interval '1 day')::date;
 for v_org in select o.id,o.name from public.tn_partner_organizations o where o.status='approved' and o.verification_status='verified' and o.is_published loop
  if exists(select 1 from public.tn_partner_impact_reports r where r.organization_id=v_org.id and r.period_start=v_start and r.period_end=v_end and r.report_title like 'Automated Community Impact Report%') then continue;end if;
  select coalesce(sum(d.event_count) filter(where d.target_type='profile' and d.event_type='profile_view'),0),coalesce(sum(d.event_count) filter(where d.target_type='profile' and d.event_type='spotlight_view'),0),coalesce(sum(d.event_count) filter(where d.target_type='event' and d.event_type='event_view'),0),coalesce(sum(d.event_count) filter(where d.target_type='event' and d.event_type='event_registration_click'),0),coalesce(sum(d.event_count) filter(where d.target_type='appearance' and d.event_type='appearance_view'),0),coalesce(sum(d.event_count) filter(where d.target_type='appearance' and d.event_type='appearance_click'),0)
  into v_profile_views,v_spotlight_views,v_event_views,v_event_clicks,v_appearance_views,v_appearance_clicks from public.tn_partner_analytics_daily d where d.organization_id=v_org.id and d.activity_date between v_start and v_end and d.referrer_host='__all__';
  select count(distinct e.session_id) into v_profile_sessions from public.tn_partner_analytics_events e where e.organization_id=v_org.id and e.target_type='profile' and e.event_type='profile_view' and e.occurred_at>=(v_start::timestamp at time zone 'America/Los_Angeles') and e.occurred_at<((v_end+1)::timestamp at time zone 'America/Los_Angeles');
  select coalesce(sum(d.event_count) filter(where d.target_type='profile' and d.event_type='profile_view'),0),coalesce(sum(d.event_count) filter(where d.target_type='event' and d.event_type='event_view'),0) into v_prev_profile_views,v_prev_event_views from public.tn_partner_analytics_daily d where d.organization_id=v_org.id and d.activity_date between v_prev_start and v_prev_end and d.referrer_host='__all__';
  select jsonb_build_object(
   'profile_page_views',v_profile_views,'profile_unique_sessions',v_profile_sessions,'spotlight_views',v_spotlight_views,'partner_event_views',v_event_views,'event_registration_clicks',v_event_clicks,'guest_appearance_views',v_appearance_views,'guest_appearance_clicks',v_appearance_clicks,
   'published_events',(select count(*) from public.tn_partner_public_events e where e.organization_id=v_org.id and e.status='published' and e.starts_at::date between v_start and v_end),
   'completed_broadcast_appearances',(select count(*) from public.tn_partner_public_appearances a where a.organization_id=v_org.id and a.status='completed' and a.scheduled_at::date between v_start and v_end),
   'approved_audience_questions',(select count(*) from public.tn_partner_audience_questions q where q.organization_id=v_org.id and q.status in ('approved','answered') and q.created_at::date between v_start and v_end),
   'poll_votes',(select count(*) from public.tn_partner_public_poll_votes v join public.tn_partner_public_polls p on p.id=v.poll_id where p.organization_id=v_org.id and v.created_at::date between v_start and v_end),
   'delivered_partner_followups',(select count(*) from public.tn_partner_broadcast_followups f where f.organization_id=v_org.id and f.status='delivered' and f.partner_visible and f.delivered_at::date between v_start and v_end),
   'published_editorial_items',(select count(*) from public.tn_partner_editorial e where e.organization_id=v_org.id and e.partner_visible and e.workflow_status='published' and e.updated_at::date between v_start and v_end),
   'referral_hosts',coalesce((select jsonb_agg(jsonb_build_object('host',x.referrer_host,'visits',x.visits) order by x.visits desc) from (select d.referrer_host,sum(d.event_count)::bigint visits from public.tn_partner_analytics_daily d where d.organization_id=v_org.id and d.activity_date between v_start and v_end and d.referrer_host not in ('','__all__') group by d.referrer_host order by visits desc limit 10)x),'[]'::jsonb),
   'comparison',jsonb_build_object('previous_month_profile_page_views',v_prev_profile_views,'previous_month_partner_event_views',v_prev_event_views,'profile_page_views_change',v_profile_views-v_prev_profile_views,'partner_event_views_change',v_event_views-v_prev_event_views),
   'measurement_note','Tracked Tacoma Nights partner page and interaction events only. Session counts are approximate browser sessions, not verified people. These figures are not total broadcast viewers, unique audience reach, or YouTube impressions.'
  ) into v_metrics;
  insert into public.tn_partner_impact_reports(organization_id,period_start,period_end,report_title,summary,metrics,status,published_at)
  values(v_org.id,v_start,v_end,'Automated Community Impact Report — '||to_char(v_start,'FMMonth YYYY'),'Automatically compiled from Tacoma Nights recorded partner activity. The report separates measured site engagement from broadcast audience figures, which are not included unless independently verified.',v_metrics,'published',now()) returning id into v_report_id;
  insert into public.tn_partner_pipeline_notifications(organization_id,recipient_user_id,notification_type,title,message,href,created_at)
  select v_org.id,m.user_id,'impact_report_ready','Your monthly community impact report is ready','Tacoma Nights has prepared your '||to_char(v_start,'FMMonth YYYY')||' community impact report.','/tacomanights/community-partners/portal/?tab=impact&report='||v_report_id::text,now()
  from public.tn_partner_members m where m.organization_id=v_org.id and m.status='active';
  v_created:=v_created+1;
 end loop;return v_created;
end;$$;
revoke all on function private.rollup_tn_partner_analytics_daily() from public,anon,authenticated;
revoke all on function private.generate_tn_partner_monthly_impact_reports() from public,anon,authenticated;
select cron.schedule('tn-partner-analytics-daily-rollup','15 10 * * *','select private.rollup_tn_partner_analytics_daily();');
select cron.schedule('tn-partner-monthly-impact-reports','0 17 5 * *','select private.generate_tn_partner_monthly_impact_reports();');
