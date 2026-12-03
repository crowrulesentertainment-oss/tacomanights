alter table public.tn_partner_members
  add column if not exists contact_email text;
create index if not exists tn_partner_members_org_status_idx
  on public.tn_partner_members(organization_id, status, member_role);