create or replace function private.tn_guard_partner_resource_match_updates()
returns trigger language plpgsql security invoker set search_path=''
as $$
declare
 requester_admin boolean;
 provider_admin boolean;
begin
 if new.need_id is distinct from old.need_id
 or new.resource_listing_id is distinct from old.resource_listing_id
 or new.requesting_organization_id is distinct from old.requesting_organization_id
 or new.offering_organization_id is distinct from old.offering_organization_id
 or new.proposed_by is distinct from old.proposed_by
 then raise exception 'Resource match identity and participating organizations cannot be changed'; end if;
 if public.tn_is_staff() then return new; end if;
 select exists(select 1 from public.tn_partner_members m where m.organization_id=old.requesting_organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')) into requester_admin;
 select exists(select 1 from public.tn_partner_members m where m.organization_id=old.offering_organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')) into provider_admin;
 if new.status is distinct from old.status then
  if requester_admin and old.status='proposed' and new.status in ('accepted','declined') then
   if new.responded_by is distinct from (select auth.uid()) or new.responded_at is null then raise exception 'A receiving partner must record its own response'; end if;
  elsif provider_admin and ((old.status='proposed' and new.status='withdrawn') or (old.status='accepted' and new.status='fulfilled')) then
   if new.responded_by is distinct from old.responded_by or new.responded_at is distinct from old.responded_at then raise exception 'Only the receiving partner can record an acceptance or decline'; end if;
  else raise exception 'This organization cannot make the requested resource match transition';
  end if;
 end if;
 return new;
end;
$$;
revoke all on function private.tn_guard_partner_resource_match_updates() from public,anon,authenticated;
drop trigger if exists tn_partner_resource_match_update_guard on public.tn_partner_resource_matches;
create trigger tn_partner_resource_match_update_guard before update on public.tn_partner_resource_matches for each row execute function private.tn_guard_partner_resource_match_updates();