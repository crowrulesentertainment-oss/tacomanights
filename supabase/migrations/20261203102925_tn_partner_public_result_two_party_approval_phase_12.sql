create table if not exists public.tn_partner_initiative_public_result_approvals (
 id uuid primary key default gen_random_uuid(), public_result_id uuid not null references public.tn_partner_initiative_public_results(id) on delete cascade,
 organization_id uuid not null references public.tn_partner_organizations(id) on delete cascade, approved_by uuid not null references auth.users(id),
 approved_at timestamptz not null default now(), unique(public_result_id,organization_id)
);
alter table public.tn_partner_initiative_public_result_approvals enable row level security;
create policy tn_partner_public_result_approvals_participant_read on public.tn_partner_initiative_public_result_approvals for select to authenticated using(tn_is_staff() or exists(
 select 1 from public.tn_partner_initiative_public_results r join public.tn_partner_joint_initiatives i on i.id=r.initiative_id
 join public.tn_partner_members m on m.organization_id in(i.organization_a_id,i.organization_b_id)
 where r.id=tn_partner_initiative_public_result_approvals.public_result_id and m.user_id=(select auth.uid()) and m.status='active'));
create policy tn_partner_public_result_approvals_member_insert on public.tn_partner_initiative_public_result_approvals for insert to authenticated with check(approved_by=(select auth.uid()) and exists(
 select 1 from public.tn_partner_initiative_public_results r join public.tn_partner_joint_initiatives i on i.id=r.initiative_id
 join public.tn_partner_members m on m.organization_id=tn_partner_initiative_public_result_approvals.organization_id
 where r.id=tn_partner_initiative_public_result_approvals.public_result_id and tn_partner_initiative_public_result_approvals.organization_id in(i.organization_a_id,i.organization_b_id)
 and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in('primary_contact','administrator')));
revoke all on public.tn_partner_initiative_public_result_approvals from anon,public;
grant select,insert on public.tn_partner_initiative_public_result_approvals to authenticated;
create schema if not exists private;
create or replace function private.tn_guard_partner_public_result_publish() returns trigger language plpgsql security invoker set search_path='' as $$
declare approval_count integer;
begin
 if new.status='approved' and old.status is distinct from 'approved' then
  select count(*) into approval_count from public.tn_partner_initiative_public_result_approvals a where a.public_result_id=new.id;
  if approval_count<2 then raise exception 'Both participating organizations must approve public sharing before publication'; end if;
  new.published_at:=coalesce(new.published_at,now());
 end if;
 return new;
end; $$;
revoke all on function private.tn_guard_partner_public_result_publish() from public,anon,authenticated;
drop trigger if exists tn_partner_public_result_two_party_approval on public.tn_partner_initiative_public_results;
create trigger tn_partner_public_result_two_party_approval before update of status on public.tn_partner_initiative_public_results for each row execute function private.tn_guard_partner_public_result_publish();