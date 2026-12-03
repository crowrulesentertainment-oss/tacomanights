create table if not exists public.tn_partner_growth_campaigns (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 created_by uuid not null references auth.users(id), title text not null check(length(btrim(title)) between 3 and 140),
 slug text not null unique check(slug ~ '^[a-z0-9][a-z0-9-]{2,79}$'),
 campaign_type text not null default 'community' check(campaign_type in ('community','event','volunteer','fundraising','awareness','membership')),
 goal text not null default '' check(length(goal)<=1200), message text not null default '' check(length(message)<=3000),
 destination_url text not null check(destination_url ~ '^https://'), cta_label text not null default 'LEARN MORE' check(length(cta_label)<=40),
 starts_at timestamptz, ends_at timestamptz,
 status text not null default 'pending_review' check(status in ('draft','pending_review','active','paused','completed','rejected')),
 staff_notes text, reviewed_by uuid references auth.users(id), reviewed_at timestamptz, created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(), constraint tn_partner_campaign_dates_check check(ends_at is null or starts_at is null or ends_at>starts_at)
);
create index if not exists tn_partner_growth_campaigns_org_idx on public.tn_partner_growth_campaigns(organization_id,created_at desc);
create index if not exists tn_partner_growth_campaigns_active_idx on public.tn_partner_growth_campaigns(status,starts_at,ends_at);
alter table public.tn_partner_growth_campaigns enable row level security;
revoke all on public.tn_partner_growth_campaigns from public,anon,authenticated;
grant select on public.tn_partner_growth_campaigns to anon,authenticated;
grant insert,update on public.tn_partner_growth_campaigns to authenticated;
create policy tn_partner_growth_campaign_public_read on public.tn_partner_growth_campaigns for select to anon,authenticated using (status='active' and (starts_at is null or starts_at<=now()) and (ends_at is null or ends_at>now()));
create policy tn_partner_growth_campaign_member_read on public.tn_partner_growth_campaigns for select to authenticated using (exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_growth_campaigns.organization_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_growth_campaign_staff_read on public.tn_partner_growth_campaigns for select to authenticated using (public.tn_is_staff());
create policy tn_partner_growth_campaign_partner_insert on public.tn_partner_growth_campaigns for insert to authenticated with check (created_by=(select auth.uid()) and status in ('draft','pending_review') and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_growth_campaigns.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')));
create policy tn_partner_growth_campaign_partner_update on public.tn_partner_growth_campaigns for update to authenticated using (status in ('draft','rejected') and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_growth_campaigns.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator'))) with check (status in ('draft','pending_review') and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_growth_campaigns.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')));
create policy tn_partner_growth_campaign_staff_update on public.tn_partner_growth_campaigns for update to authenticated using (public.tn_is_staff()) with check (public.tn_is_staff());
create table if not exists public.tn_partner_campaign_clicks (
 id uuid primary key default gen_random_uuid(), campaign_id uuid not null references public.tn_partner_growth_campaigns(id) on delete cascade,
 organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade, click_id uuid not null unique,
 session_id uuid not null, referrer_host text not null default '' check(length(referrer_host)<=255 and referrer_host !~ '[/@?#]'), clicked_at timestamptz not null default now()
);
create index if not exists tn_partner_campaign_clicks_org_time_idx on public.tn_partner_campaign_clicks(organization_id,clicked_at desc);
alter table public.tn_partner_campaign_clicks enable row level security;
revoke all on public.tn_partner_campaign_clicks from public,anon,authenticated;
grant insert on public.tn_partner_campaign_clicks to anon,authenticated;
grant select on public.tn_partner_campaign_clicks to authenticated;
create policy tn_partner_campaign_click_public_insert on public.tn_partner_campaign_clicks for insert to anon,authenticated with check (exists(select 1 from public.tn_partner_growth_campaigns c join public.tn_partner_organizations o on o.id=c.organization_id where c.id=tn_partner_campaign_clicks.campaign_id and c.organization_id=tn_partner_campaign_clicks.organization_id and c.status='active' and (c.starts_at is null or c.starts_at<=now()) and (c.ends_at is null or c.ends_at>now()) and o.status='approved' and o.verification_status='verified' and o.is_published));
create policy tn_partner_campaign_click_partner_read on public.tn_partner_campaign_clicks for select to authenticated using (public.tn_is_staff() or exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_campaign_clicks.organization_id and m.user_id=(select auth.uid()) and m.status='active'));
create table if not exists public.tn_partner_growth_preferences (
 organization_id uuid primary key references public.tn_partner_organizations(id) on delete cascade, growth_tips_opt_in boolean not null default false,
 digest_frequency text not null default 'monthly' check(digest_frequency in ('none','monthly','weekly')), campaign_reminders boolean not null default true,
 audience_growth_tips boolean not null default true, updated_by uuid references auth.users(id), updated_at timestamptz not null default now()
);
alter table public.tn_partner_growth_preferences enable row level security;
revoke all on public.tn_partner_growth_preferences from public,anon,authenticated;
grant select,insert,update on public.tn_partner_growth_preferences to authenticated;
create policy tn_partner_growth_preferences_member_read on public.tn_partner_growth_preferences for select to authenticated using (public.tn_is_staff() or exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_growth_preferences.organization_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_growth_preferences_contact_write on public.tn_partner_growth_preferences for all to authenticated using (exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_growth_preferences.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator'))) with check (updated_by=(select auth.uid()) and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_growth_preferences.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')));
create or replace function private.create_tn_partner_growth_nudges() returns integer language plpgsql security definer set search_path='' as $$
declare v_org record;v_count integer:=0;v_profile bigint;v_event bigint;v_clicks bigint;v_drafts bigint;v_message text;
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
   elsif v_event=0 then v_message:=v_message||' Tip: submit an upcoming event so audiences have a timely reason to visit your profile.';
   elsif v_drafts>0 then v_message:=v_message||' You have '||v_drafts||' campaign draft(s) awaiting your attention or resubmission.';
   else v_message:=v_message||' Keep your profile and event information current, then share your campaign link across your own channels.'; end if;
  end if;
  if not exists(select 1 from public.tn_partner_pipeline_notifications n where n.organization_id=v_org.id and n.recipient_user_id=v_org.user_id and n.notification_type='partner_growth_digest' and n.created_at>now()-interval '28 days') then
   insert into public.tn_partner_pipeline_notifications(organization_id,recipient_user_id,notification_type,title,message,href,created_at) values(v_org.id,v_org.user_id,'partner_growth_digest','Your community growth check-in',v_message,'/tacomanights/community-partners/portal/?tab=growth',now());v_count:=v_count+1;
  end if;
 end loop;return v_count;
end;$$;
revoke all on function private.create_tn_partner_growth_nudges() from public,anon,authenticated;
select cron.schedule('tn-partner-growth-monthly-nudges','0 17 1 * *','select private.create_tn_partner_growth_nudges();');