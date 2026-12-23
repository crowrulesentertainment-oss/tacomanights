-- Connect approved partner-account applications to managed organization records.
-- Approval provisions a pending-verification organization and creator-owner membership.
alter table public.tn_partner_memberships
  add column if not exists organization_id uuid references public.community_organizations(id) on delete set null,
  add column if not exists reviewed_by uuid references auth.users(id) on delete set null,
  add column if not exists reviewed_at timestamptz,
  add column if not exists review_notes text not null default '';

create index if not exists tn_partner_memberships_organization_id_idx
  on public.tn_partner_memberships(organization_id);

drop policy if exists "Partners can update their own application" on public.tn_partner_memberships;
drop policy if exists "Partners can update their pending application" on public.tn_partner_memberships;
create policy "Partners can update their pending application"
on public.tn_partner_memberships for update to authenticated
using (auth.uid() = user_id and application_status = 'pending')
with check (auth.uid() = user_id and application_status = 'pending');

drop policy if exists "Mission Control can read partner applications" on public.tn_partner_memberships;
create policy "Mission Control can read partner applications"
on public.tn_partner_memberships for select to authenticated
using (public.tn_mc_has_page_access('partners','view'));

drop policy if exists "Mission Control can review partner applications" on public.tn_partner_memberships;
create policy "Mission Control can review partner applications"
on public.tn_partner_memberships for update to authenticated
using (public.tn_mc_has_page_access('partners','update'))
with check (public.tn_mc_has_page_access('partners','update'));

create or replace function private.protect_partner_application_review_fields()
returns trigger language plpgsql set search_path = ''
as $$
begin
 if auth.uid() = old.user_id
    and not coalesce(public.tn_mc_has_page_access('partners','update'),false) then
  new.organization_id := old.organization_id;
  new.reviewed_by := old.reviewed_by;
  new.reviewed_at := old.reviewed_at;
  new.review_notes := old.review_notes;
  new.application_status := old.application_status;
 end if;
 return new;
end;
$$;
revoke all on function private.protect_partner_application_review_fields() from public,anon,authenticated;
drop trigger if exists aaa_protect_partner_application_review_fields on public.tn_partner_memberships;
create trigger aaa_protect_partner_application_review_fields
before update on public.tn_partner_memberships
for each row execute function private.protect_partner_application_review_fields();

create or replace function private.provision_partner_organization_after_approval()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare v_slug text; v_email text;
begin
 if new.application_status = 'approved'
    and old.application_status is distinct from 'approved'
    and new.organization_id is null then
  v_slug := trim(both '-' from pg_catalog.regexp_replace(pg_catalog.lower(coalesce(new.organization_name,'partner')),'[^a-z0-9]+','-','g'));
  if v_slug = '' then v_slug := 'partner'; end if;
  v_slug := pg_catalog.left(v_slug,70)||'-'||pg_catalog.left(new.user_id::text,8);
  select u.email into v_email from auth.users u where u.id=new.user_id;
  insert into public.community_organizations(
    name,slug,organization_type,description,website_url,email,address,service_area,
    verification_status,verification_notes,created_by,verified_by,verified_at
  ) values (
    new.organization_name,v_slug,new.partner_type,coalesce(new.partnership_goals,''),
    new.website_url,v_email,coalesce(new.location,''),
    coalesce(nullif(new.location,''),'Pierce County, Washington'),
    'pending','',new.user_id,null,null
  ) returning id into new.organization_id;
 end if;
 if new.application_status in ('approved','declined','needs_info','reviewing')
    and old.application_status is distinct from new.application_status then
  new.reviewed_at := pg_catalog.now();
  new.reviewed_by := auth.uid();
 end if;
 new.updated_at := pg_catalog.now();
 return new;
end;
$$;
revoke all on function private.provision_partner_organization_after_approval() from public,anon,authenticated;
drop trigger if exists tn_partner_provision_organization_after_approval on public.tn_partner_memberships;
create trigger tn_partner_provision_organization_after_approval
before update of application_status on public.tn_partner_memberships
for each row execute function private.provision_partner_organization_after_approval();

-- Allow the applicant-owner to complete the organization profile while it is
-- awaiting verification. This helper deliberately does not grant marketplace access.
create or replace function private.is_org_account_manager(p_org uuid)
returns boolean language sql stable security definer set search_path = ''
as $fn$
 select auth.uid() is not null and exists(
  select 1 from public.organization_members m
  where m.organization_id=p_org and m.user_id=(select auth.uid())
    and m.status='active' and m.role in ('owner','admin','coordinator')
 )
$fn$;
revoke all on function private.is_org_account_manager(uuid) from public,anon,authenticated;
grant execute on function private.is_org_account_manager(uuid) to authenticated;

-- Allow approved organization managers to maintain their profiles while preserving
-- all verification and ownership fields for Mission Control.
drop policy if exists organizations_manager_update on public.community_organizations;
create policy organizations_manager_update on public.community_organizations
for update to authenticated
using (private.is_org_account_manager(id))
with check (private.is_org_account_manager(id));

create or replace function private.protect_organization_verification_fields()
returns trigger language plpgsql set search_path = ''
as $$
begin
 if private.is_org_account_manager(old.id)
    and not coalesce(public.tn_mc_has_page_access('partners','update'),false) then
  new.verification_status := old.verification_status;
  new.verification_notes := old.verification_notes;
  new.verified_by := old.verified_by;
  new.verified_at := old.verified_at;
  new.created_by := old.created_by;
  new.slug := old.slug;
  new.organization_type := old.organization_type;
 end if;
 new.updated_at := pg_catalog.now();
 return new;
end;
$$;
revoke all on function private.protect_organization_verification_fields() from public,anon,authenticated;
drop trigger if exists aaa_protect_organization_verification_fields on public.community_organizations;
create trigger aaa_protect_organization_verification_fields
before update on public.community_organizations
for each row execute function private.protect_organization_verification_fields();

comment on column public.tn_partner_memberships.organization_id is
'Organization created automatically when Mission Control approves this partner application. Organization verification remains a separate administrative step.';
