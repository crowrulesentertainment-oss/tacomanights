create or replace function public.tn_partner_review_volunteer_application(p_application_id uuid,p_status text)
returns text language plpgsql security definer set search_path=public,pg_temp as $$
declare v_org uuid;v_capacity integer;v_opportunity uuid;v_status text;
begin
 if auth.uid() is null or p_status not in ('accepted','declined') then raise exception 'Not authorized or invalid review status'; end if;
 select o.id,o.organization_id,o.capacity into v_opportunity,v_org,v_capacity from public.tn_partner_volunteer_applications a join public.tn_partner_volunteer_opportunities o on o.id=a.opportunity_id where a.id=p_application_id for update of o;
 if v_opportunity is null then raise exception 'Application not found'; end if;
 if not public.tn_is_staff() and not exists(select 1 from public.tn_partner_members m where m.organization_id=v_org and m.user_id=auth.uid() and m.status='active' and m.member_role in ('primary_contact','administrator','manager')) then raise exception 'You cannot review applications for this organization'; end if;
 select status into v_status from public.tn_partner_volunteer_applications where id=p_application_id for update;
 if v_status<>'applied' then raise exception 'This application has already been reviewed or withdrawn'; end if;
 if p_status='accepted' and v_capacity is not null and (select count(*) from public.tn_partner_volunteer_applications where opportunity_id=v_opportunity and status='accepted')>=v_capacity then raise exception 'This volunteer opportunity has reached capacity'; end if;
 update public.tn_partner_volunteer_applications set status=p_status,reviewed_by=auth.uid(),reviewed_at=now(),updated_at=now() where id=p_application_id;
 return p_status;
end $$;
revoke all on function public.tn_partner_review_volunteer_application(uuid,text) from public,anon;
grant execute on function public.tn_partner_review_volunteer_application(uuid,text) to authenticated;
drop policy if exists "partner volunteer managers review" on public.tn_partner_volunteer_applications;
drop policy if exists "partner opportunities managers create" on public.tn_partner_volunteer_opportunities;
create policy "partner opportunities managers create" on public.tn_partner_volunteer_opportunities for insert to authenticated with check(
 created_by=(select auth.uid()) and exists(select 1 from public.tn_partner_members m join public.tn_partner_organizations o on o.id=m.organization_id where m.organization_id=tn_partner_volunteer_opportunities.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager') and (tn_partner_volunteer_opportunities.status<>'published' or (o.status='approved' and o.verification_status='verified' and o.is_published)))
);
drop policy if exists "partner opportunities managers update" on public.tn_partner_volunteer_opportunities;
create policy "partner opportunities managers update" on public.tn_partner_volunteer_opportunities for update to authenticated using(
 exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_volunteer_opportunities.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager')) or tn_is_staff()
) with check(
 exists(select 1 from public.tn_partner_members m join public.tn_partner_organizations o on o.id=m.organization_id where m.organization_id=tn_partner_volunteer_opportunities.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager') and (tn_partner_volunteer_opportunities.status<>'published' or (o.status='approved' and o.verification_status='verified' and o.is_published))) or tn_is_staff()
);
create or replace function public.tn_partner_protect_volunteer_application_identity() returns trigger language plpgsql set search_path=public,pg_temp as $$ begin
 if new.opportunity_id is distinct from old.opportunity_id or new.volunteer_user_id is distinct from old.volunteer_user_id then raise exception 'Volunteer application identity cannot be changed'; end if; return new; end $$;
revoke all on function public.tn_partner_protect_volunteer_application_identity() from public,anon,authenticated;
drop trigger if exists tn_partner_protect_volunteer_application_identity on public.tn_partner_volunteer_applications;
create trigger tn_partner_protect_volunteer_application_identity before update on public.tn_partner_volunteer_applications for each row execute function public.tn_partner_protect_volunteer_application_identity();
create or replace function public.tn_partner_protect_impact_metric_identity() returns trigger language plpgsql set search_path=public,pg_temp as $$ begin
 if new.organization_id is distinct from old.organization_id or new.reported_by is distinct from old.reported_by then raise exception 'Impact metric ownership cannot be changed'; end if;
 if not public.tn_is_staff() and (new.reviewed_by is distinct from old.reviewed_by or new.reviewed_at is distinct from old.reviewed_at or new.review_note is distinct from old.review_note) then raise exception 'Only Tacoma Nights staff can change impact review fields'; end if; return new; end $$;
revoke all on function public.tn_partner_protect_impact_metric_identity() from public,anon,authenticated;
drop trigger if exists tn_partner_protect_impact_metric_identity on public.tn_partner_impact_metrics;
create trigger tn_partner_protect_impact_metric_identity before update on public.tn_partner_impact_metrics for each row execute function public.tn_partner_protect_impact_metric_identity();
drop policy if exists "partner impact metrics member update draft" on public.tn_partner_impact_metrics;
create policy "partner impact metrics member update draft" on public.tn_partner_impact_metrics for update to authenticated using(
 reported_by=(select auth.uid()) and status in ('draft','rejected') and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_impact_metrics.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager'))
) with check(
 reported_by=(select auth.uid()) and status in ('draft','submitted','rejected') and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_partner_impact_metrics.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager'))
);