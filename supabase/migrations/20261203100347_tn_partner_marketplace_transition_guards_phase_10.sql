create or replace function private.tn_guard_partner_collaboration_request_update()
returns trigger language plpgsql security invoker set search_path='' as $$
begin
 if public.tn_is_staff() then new.updated_at:=now(); return new; end if;
 if new.from_organization_id is distinct from old.from_organization_id or new.to_organization_id is distinct from old.to_organization_id or new.created_by is distinct from old.created_by or new.title is distinct from old.title or new.collaboration_type is distinct from old.collaboration_type or new.proposal is distinct from old.proposal or new.desired_outcome is distinct from old.desired_outcome or new.preferred_timing is distinct from old.preferred_timing or new.created_at is distinct from old.created_at then raise exception 'Collaboration proposal details cannot be changed after submission'; end if;
 if old.status='pending' and new.status='withdrawn' and old.created_by=(select auth.uid()) then
  if new.responded_by is distinct from old.responded_by or new.responded_at is distinct from old.responded_at then raise exception 'A sender cannot set recipient response fields'; end if;
 elsif old.status='pending' and new.status in ('accepted','declined') and new.responded_by=(select auth.uid()) and new.responded_at is not null and exists(select 1 from public.tn_partner_members m where m.organization_id=old.to_organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator')) then null;
 else raise exception 'You are not allowed to make this collaboration status change';
 end if;
 new.updated_at:=now(); return new;
end; $$;
revoke all on function private.tn_guard_partner_collaboration_request_update() from public,anon,authenticated;
drop trigger if exists tn_partner_collaboration_request_guard on public.tn_partner_collaboration_requests;
create trigger tn_partner_collaboration_request_guard before update on public.tn_partner_collaboration_requests for each row execute function private.tn_guard_partner_collaboration_request_update();
create or replace function private.tn_guard_partner_resource_listing_update()
returns trigger language plpgsql security invoker set search_path='' as $$
begin
 if public.tn_is_staff() then new.updated_at:=now(); return new; end if;
 if new.organization_id is distinct from old.organization_id or new.created_by is distinct from old.created_by or new.reviewed_by is distinct from old.reviewed_by or new.reviewed_at is distinct from old.reviewed_at or new.published_at is distinct from old.published_at or new.staff_note is distinct from old.staff_note then raise exception 'Resource listing ownership and review fields are staff controlled'; end if;
 if old.status='published' then raise exception 'Published listings cannot be edited by partners'; end if;
 if new.status not in ('draft','pending_review','closed') then raise exception 'Invalid partner listing status change'; end if;
 new.updated_at:=now(); return new;
end; $$;
revoke all on function private.tn_guard_partner_resource_listing_update() from public,anon,authenticated;
drop trigger if exists tn_partner_resource_listing_guard on public.tn_partner_resource_listings;
create trigger tn_partner_resource_listing_guard before update on public.tn_partner_resource_listings for each row execute function private.tn_guard_partner_resource_listing_update();
