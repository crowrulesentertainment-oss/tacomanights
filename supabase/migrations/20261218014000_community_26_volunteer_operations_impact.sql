-- Community 26.0 partner operations and impact reporting.
alter table public.community_volunteer_service_hours add column if not exists organization_id uuid references public.tn_partner_organizations(id) on delete set null;
alter table public.community_volunteer_service_hours add column if not exists team_id uuid references public.community_volunteer_teams(id) on delete set null;
alter table public.community_volunteer_service_hours add column if not exists source_attendance_id uuid unique references public.community_volunteer_shift_attendance(id) on delete set null;
create index if not exists community_volunteer_hours_org_idx on public.community_volunteer_service_hours(organization_id,status,service_date desc);
create table if not exists public.tn_partner_volunteer_impact_reports (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade,
 period_start date not null, period_end date not null, report_title text not null check(char_length(report_title) between 3 and 140),
 summary text not null default '' check(char_length(summary)<=2000), verified_hours numeric(10,2) not null default 0,
 attended_shifts integer not null default 0, unique_volunteers integer not null default 0, service_entries integer not null default 0,
 status text not null default 'draft' check(status in ('draft','submitted','published','returned')),
 prepared_by uuid not null references auth.users(id), reviewed_by uuid references auth.users(id), reviewed_at timestamptz,
 review_note text not null default '' check(char_length(review_note)<=700), published_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(), check(period_end>=period_start)
);
create index if not exists tn_partner_volunteer_impact_reports_org_idx on public.tn_partner_volunteer_impact_reports(organization_id,status,period_end desc);
alter table public.tn_partner_volunteer_impact_reports enable row level security;
create policy "Partner managers read own volunteer impact reports" on public.tn_partner_volunteer_impact_reports for select to authenticated using (
 exists(select 1 from public.tn_partner_members m where m.organization_id=organization_id and m.user_id=(select auth.uid()) and m.status='active')
 or (select tn_is_staff())
);
revoke all on public.tn_partner_volunteer_impact_reports from anon,public;
grant select,insert,update on public.tn_partner_volunteer_impact_reports to authenticated;
drop policy if exists "Partner managers view organization service hours" on public.community_volunteer_service_hours;
create policy "Partner managers view organization service hours" on public.community_volunteer_service_hours for select to authenticated using (
 organization_id is not null and exists(select 1 from public.tn_partner_volunteer_opportunities o join public.tn_partner_members m on m.organization_id=o.organization_id
 where o.id=community_volunteer_service_hours.opportunity_id and o.organization_id=community_volunteer_service_hours.organization_id
 and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager'))
);
drop policy if exists "Partner managers review organization hours" on public.community_volunteer_service_hours;
create policy "Partner managers review organization hours" on public.community_volunteer_service_hours for update to authenticated
 using (organization_id is not null and exists(select 1 from public.tn_partner_members m where m.organization_id=community_volunteer_service_hours.organization_id
 and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager')))
 with check (organization_id is not null and status in ('approved','rejected') and reviewed_by=(select auth.uid()) and reviewed_at is not null
 and exists(select 1 from public.tn_partner_members m where m.organization_id=community_volunteer_service_hours.organization_id
 and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager')));
drop policy if exists "Partner managers view organization shift signups" on public.community_volunteer_shift_signups;
create policy "Partner managers view organization shift signups" on public.community_volunteer_shift_signups for select to authenticated using (
 exists(select 1 from public.community_volunteer_shifts sh join public.tn_partner_volunteer_opportunities o on o.id=sh.opportunity_id
 join public.tn_partner_members m on m.organization_id=o.organization_id where sh.id=community_volunteer_shift_signups.shift_id
 and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager'))
 or exists(select 1 from public.community_volunteer_shifts sh join public.community_volunteer_teams t on t.id=sh.team_id
 where sh.id=community_volunteer_shift_signups.shift_id and t.team_lead=(select auth.uid()))
);
drop policy if exists "Partner managers view organization shift attendance" on public.community_volunteer_shift_attendance;
create policy "Partner managers view organization shift attendance" on public.community_volunteer_shift_attendance for select to authenticated using (
 exists(select 1 from public.community_volunteer_shift_signups s join public.community_volunteer_shifts sh on sh.id=s.shift_id
 join public.tn_partner_volunteer_opportunities o on o.id=sh.opportunity_id join public.tn_partner_members m on m.organization_id=o.organization_id
 where s.id=community_volunteer_shift_attendance.signup_id and m.user_id=(select auth.uid()) and m.status='active'
 and m.member_role in ('primary_contact','administrator','manager'))
 or exists(select 1 from public.community_volunteer_shift_signups s join public.community_volunteer_shifts sh on sh.id=s.shift_id
 join public.community_volunteer_teams t on t.id=sh.team_id where s.id=community_volunteer_shift_attendance.signup_id and t.team_lead=(select auth.uid()))
);
create or replace function public.tn_partner_mark_volunteer_attendance(p_signup_id uuid,p_status text,p_hours numeric default null,p_review_note text default '')
returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare v_user uuid:=auth.uid(); v_signup public.community_volunteer_shift_signups%rowtype; v_shift public.community_volunteer_shifts%rowtype;
v_org uuid; v_attendance uuid; v_hours numeric(5,2); v_service_date date;
begin
if v_user is null then raise exception 'Authentication required'; end if;
if p_status not in ('attended','no_show') then raise exception 'Invalid attendance status'; end if;
select * into v_signup from public.community_volunteer_shift_signups where id=p_signup_id;
if not found then raise exception 'Volunteer signup not found'; end if;
select * into v_shift from public.community_volunteer_shifts where id=v_signup.shift_id;
select o.organization_id into v_org from public.tn_partner_volunteer_opportunities o where o.id=v_shift.opportunity_id;
if not (public.crowrules_is_admin() or exists(select 1 from public.tn_partner_members m where m.organization_id=v_org and m.user_id=v_user and m.status='active' and m.member_role in ('primary_contact','administrator','manager'))
or exists(select 1 from public.community_volunteer_teams t where t.id=v_shift.team_id and t.team_lead=v_user)) then raise exception 'Not authorized for this shift'; end if;
if v_signup.status<>'confirmed' then raise exception 'Only confirmed volunteer signups can be marked'; end if;
insert into public.community_volunteer_shift_attendance(signup_id,status,marked_by,marked_at) values(p_signup_id,p_status,v_user,now())
on conflict(signup_id) do update set status=excluded.status,marked_by=excluded.marked_by,marked_at=excluded.marked_at returning id into v_attendance;
if p_status='attended' then
v_hours:=coalesce(p_hours,round(extract(epoch from(v_shift.ends_at-v_shift.starts_at))/3600,2));
if v_hours<=0 or v_hours>24 then raise exception 'Hours must be greater than zero and no more than 24'; end if;
v_service_date:=(v_shift.starts_at at time zone 'America/Los_Angeles')::date;
insert into public.community_volunteer_service_hours(user_id,opportunity_id,shift_id,service_date,hours,activity,reflection,status,reviewed_by,reviewed_at,review_note,organization_id,team_id,source_attendance_id)
values(v_signup.user_id,v_shift.opportunity_id,v_shift.id,v_service_date,v_hours,v_shift.title,'Verified from recorded shift attendance.','approved',v_user,now(),left(coalesce(p_review_note,''),500),v_org,v_shift.team_id,v_attendance)
on conflict(source_attendance_id) do update set hours=excluded.hours,status='approved',reviewed_by=v_user,reviewed_at=now(),review_note=left(coalesce(p_review_note,''),500),organization_id=v_org,team_id=v_shift.team_id;
else delete from public.community_volunteer_service_hours where source_attendance_id=v_attendance; end if;
return v_attendance; end $$;
revoke all on function public.tn_partner_mark_volunteer_attendance(uuid,text,numeric,text) from public,anon;
grant execute on function public.tn_partner_mark_volunteer_attendance(uuid,text,numeric,text) to authenticated;
create or replace function public.tn_partner_generate_volunteer_impact_report(p_organization_id uuid,p_period_start date,p_period_end date,p_title text,p_summary text default '')
returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare v_user uuid:=auth.uid(); v_id uuid; v_hours numeric(10,2); v_shifts integer; v_volunteers integer; v_entries integer;
begin if v_user is null then raise exception 'Authentication required'; end if;
if p_period_end<p_period_start then raise exception 'Invalid reporting period'; end if;
if not exists(select 1 from public.tn_partner_members m where m.organization_id=p_organization_id and m.user_id=v_user and m.status='active' and m.member_role in ('primary_contact','administrator','manager')) and not public.tn_is_staff() then raise exception 'Partner manager access required'; end if;
select coalesce(sum(h.hours),0),count(*),count(distinct h.user_id) into v_hours,v_entries,v_volunteers from public.community_volunteer_service_hours h
where h.organization_id=p_organization_id and h.status='approved' and h.service_date between p_period_start and p_period_end;
select count(*) into v_shifts from public.community_volunteer_shift_attendance a join public.community_volunteer_shift_signups s on s.id=a.signup_id
join public.community_volunteer_shifts sh on sh.id=s.shift_id join public.tn_partner_volunteer_opportunities o on o.id=sh.opportunity_id
where o.organization_id=p_organization_id and a.status='attended' and (sh.starts_at at time zone 'America/Los_Angeles')::date between p_period_start and p_period_end;
insert into public.tn_partner_volunteer_impact_reports(organization_id,period_start,period_end,report_title,summary,verified_hours,attended_shifts,unique_volunteers,service_entries,status,prepared_by)
values(p_organization_id,p_period_start,p_period_end,left(p_title,140),left(coalesce(p_summary,''),2000),v_hours,v_shifts,v_volunteers,v_entries,'draft',v_user) returning id into v_id; return v_id; end $$;
revoke all on function public.tn_partner_generate_volunteer_impact_report(uuid,date,date,text,text) from public,anon;
grant execute on function public.tn_partner_generate_volunteer_impact_report(uuid,date,date,text,text) to authenticated;
create or replace function public.tn_partner_review_volunteer_impact_report(p_report_id uuid,p_status text,p_note text default '')
returns void language plpgsql security definer set search_path=public,pg_temp as $$
begin if not public.tn_is_staff() then raise exception 'Staff authorization required'; end if;
if p_status not in ('published','returned') then raise exception 'Invalid report status'; end if;
update public.tn_partner_volunteer_impact_reports set status=p_status,reviewed_by=auth.uid(),reviewed_at=now(),review_note=left(coalesce(p_note,''),700),
published_at=case when p_status='published' then now() else null end,updated_at=now() where id=p_report_id;
if not found then raise exception 'Report not found'; end if; end $$;
revoke all on function public.tn_partner_review_volunteer_impact_report(uuid,text,text) from public,anon;
grant execute on function public.tn_partner_review_volunteer_impact_report(uuid,text,text) to authenticated;