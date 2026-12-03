-- Notifications are private user records. Remove the default/public API grant from anon.
revoke all on public.tn_community_partner_notifications from anon, public;
grant select,insert,update on public.tn_community_partner_notifications to authenticated;

-- Prevent partner managers from pointing profile imagery at another organization's storage folder.
create or replace function public.tn_cp_guard_profile_fields()
returns trigger language plpgsql security invoker set search_path = public
as $$
begin
  if not public.tn_is_staff() and (
    new.id is distinct from old.id
    or new.slug is distinct from old.slug
    or new.organization_name is distinct from old.organization_name
    or new.category is distinct from old.category
    or new.status is distinct from old.status
    or new.is_published is distinct from old.is_published
    or new.featured_until is distinct from old.featured_until
    or new.approved_at is distinct from old.approved_at
    or new.approved_by is distinct from old.approved_by
    or new.created_at is distinct from old.created_at
    or (new.logo_path is distinct from old.logo_path and new.logo_path is not null and split_part(new.logo_path,'/',1) <> old.id::text)
    or (new.cover_path is distinct from old.cover_path and new.cover_path is not null and split_part(new.cover_path,'/',1) <> old.id::text)
  ) then
    raise exception 'Only Tacoma Nights staff may change partner identity, approval, or publication settings';
  end if;
  new.updated_at = now();
  return new;
end;
$$;
revoke all on function public.tn_cp_guard_profile_fields() from public, anon;
grant execute on function public.tn_cp_guard_profile_fields() to authenticated;
