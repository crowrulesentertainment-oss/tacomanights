drop policy if exists tn_partner_growth_campaign_partner_update on public.tn_partner_growth_campaigns;
create policy tn_partner_growth_campaign_partner_update on public.tn_partner_growth_campaigns for update to authenticated
using (status in ('draft','rejected') and created_by=(select auth.uid()) and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_growth_campaigns.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')))
with check (created_by=(select auth.uid()) and status in ('draft','pending_review') and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_growth_campaigns.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')));
create or replace function private.create_tn_partner_growth_nudges() returns integer language plpgsql security definer set search_path='' as $$
declare v_org record;v_campaign record;v_count integer:=0;v_profile bigint;v_event bigint;v_clicks bigint;v_drafts bigint;v_message text;
begin
 for v_org in select o.id,o.name,m.user_id,p.audience_growth_tips,p.campaign_reminders from public.tn_partner_organizations o join public.tn_partner_growth_preferences p on p.organization_id=o.id join public.tn_partner_members m on m.organization_id=o.id and m.status='active' and m.member_role in ('primary_contact','administrator') where o.status='approved' and o.verification_status='verified' and o.is_published and p.growth_tips_opt_in and p.digest_frequency<>'none'
 loop
  select coalesce(sum(event_count),0) into v_profile from public.tn_partner_analytics_daily where organization_id=v_org.id and target_type='profile' and event_type='profile_view' and referrer_host='__all__' and activity_date>=((now() at time zone 'America/Los_Angeles')::date-30);
  select coalesce(sum(event_count),0) into v_event from public.tn_partner_analytics_daily where organization_id=v_org.id and target_type='event' and event_type='event_view' and referrer_host='__all__' and activity_date>=((now() at time zone 'America/Los_Angeles')::date-30);
  select count(*) into v_clicks from public.tn_partner_campaign_clicks where organization_id=v_org.id and clicked_at>=now()-interval '30 days';
  select count(*) into v_drafts from public.tn_partner_growth_campaigns where organization_id=v_org.id and status in ('draft','rejected');
  v_message:='Your last-30-day Tacoma Nights snapshot: '||v_profile||' profile views, '||v_event||' event views and '||v_clicks||' tracked campaign link clicks.';
  if v_org.audience_growth_tips then
   if v_profile=0 then v_message:=v_message||' Tip: refresh your public profile description and share your directory link with your community.';
   elsif v_event=0 then v_message:=v_message||' Tip: submit an upcoming community event to give audiences a timely reason to visit your profile.';
   elsif v_drafts>0 then v_message:=v_message||' You have '||v_drafts||' campaign draft(s) awaiting your attention or resubmission.';
   else v_message:=v_message||' Keep your profile and event information current, then share your campaign link across your own channels.'; end if;
  end if;
  if not exists(select 1 from public.tn_partner_pipeline_notifications n where n.organization_id=v_org.id and n.recipient_user_id=v_org.user_id and n.notification_type='partner_growth_digest' and n.created_at>now()-interval '28 days') then
   insert into public.tn_partner_pipeline_notifications(organization_id,recipient_user_id,notification_type,title,message,href,created_at) values(v_org.id,v_org.user_id,'partner_growth_digest','Your community growth check-in',v_message,'/tacomanights/community-partners/portal/?tab=growth',now());v_count:=v_count+1;
  end if;
  if v_org.campaign_reminders then
   for v_campaign in select c.id,c.title,c.slug,c.ends_at from public.tn_partner_growth_campaigns c where c.organization_id=v_org.id and c.status='active' and c.ends_at>now() and c.ends_at<=now()+interval '7 days'
   loop
    if not exists(select 1 from public.tn_partner_pipeline_notifications n where n.organization_id=v_org.id and n.recipient_user_id=v_org.user_id and n.notification_type='growth_campaign_ending' and n.message like '%'||v_campaign.slug||'%' and n.created_at>now()-interval '7 days') then
     insert into public.tn_partner_pipeline_notifications(organization_id,recipient_user_id,notification_type,title,message,href,created_at)
     values(v_org.id,v_org.user_id,'growth_campaign_ending','Your campaign ends soon','Your campaign "'||v_campaign.title||'" ends on '||to_char(v_campaign.ends_at at time zone 'America/Los_Angeles','FMMonth DD, YYYY')||'. Share it before it closes. Campaign reference: '||v_campaign.slug,'/tacomanights/community-partners/portal/?tab=growth',now());v_count:=v_count+1;
    end if;
   end loop;
  end if;
 end loop;return v_count;
end;$$;
revoke all on function private.create_tn_partner_growth_nudges() from public,anon,authenticated;