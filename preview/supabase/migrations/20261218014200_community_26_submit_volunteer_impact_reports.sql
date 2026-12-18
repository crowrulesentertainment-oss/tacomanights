-- Partner impact report submission workflow.
create or replace function public.tn_partner_submit_volunteer_impact_report(p_report_id uuid)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare v_report public.tn_partner_volunteer_impact_reports%rowtype;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 select * into v_report from public.tn_partner_volunteer_impact_reports where id=p_report_id;
 if not found then raise exception 'Report not found'; end if;
 if v_report.prepared_by<>auth.uid() and not public.tn_is_staff() then raise exception 'Only the report author can submit this report'; end if;
 if not exists(select 1 from public.tn_partner_members m where m.organization_id=v_report.organization_id and m.user_id=auth.uid() and m.status='active' and m.member_role in ('primary_contact','administrator','manager')) and not public.tn_is_staff() then raise exception 'Partner manager access required'; end if;
 if v_report.status not in ('draft','returned') then raise exception 'Only draft or returned reports can be submitted'; end if;
 update public.tn_partner_volunteer_impact_reports set status='submitted',updated_at=now() where id=p_report_id;
end $$;
revoke all on function public.tn_partner_submit_volunteer_impact_report(uuid) from public,anon;
grant execute on function public.tn_partner_submit_volunteer_impact_report(uuid) to authenticated;