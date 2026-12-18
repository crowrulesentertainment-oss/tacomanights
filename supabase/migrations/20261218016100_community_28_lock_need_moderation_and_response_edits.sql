drop policy if exists "partner managers update organization needs" on public.tn_community_service_needs;
create policy "partner managers edit pending organization needs" on public.tn_community_service_needs for update to authenticated
using(status='pending' and organization_id is not null and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_community_service_needs.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager')))
with check(status='pending' and organization_id is not null and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_community_service_needs.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager')));
create or replace function public.tn_guard_service_need_response() returns trigger language plpgsql set search_path=public,pg_temp as $$
begin
 if new.need_id<>old.need_id or new.responder_user_id<>old.responder_user_id or new.created_at<>old.created_at then raise exception 'Response identity cannot be changed'; end if;
 if new.message<>old.message then raise exception 'Response message cannot be edited'; end if;
 if auth.uid()=old.responder_user_id then
  if old.status<>'submitted' or new.status<>'withdrawn' then raise exception 'Volunteers may only withdraw pending responses'; end if;
  new.reviewed_by:=null;new.reviewed_at:=null;
 elsif new.status is distinct from old.status and new.status in ('accepted','declined') then
  new.reviewed_by:=auth.uid();new.reviewed_at:=now();
 else
  new.reviewed_by:=old.reviewed_by;new.reviewed_at:=old.reviewed_at;
 end if;
 return new;
end $$;