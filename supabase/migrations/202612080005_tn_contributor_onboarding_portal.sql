-- Contributor-facing onboarding access, layered on migration 004.
-- Apply only after reviewing migrations 001–004 against the shared CrowRules project.
-- Contributors can read their own onboarding plan and append their own acknowledgements.
-- Managers retain control of checklist, assignment, status and internal notes.

create table if not exists public.tn_onboarding_acknowledgements (
  id uuid primary key default gen_random_uuid(),
  team_member_id uuid not null references public.tn_team_members(id) on delete cascade,
  item_key text not null check (item_key in (
    'network_orientation','show_orientation','volunteer_disclosure',
    'editorial_standards','communications_safety','production_readiness'
  )),
  document_version text not null,
  acknowledged_at timestamptz not null default now(),
  unique (team_member_id, item_key, document_version)
);

create index if not exists tn_onboarding_ack_member_idx
  on public.tn_onboarding_acknowledgements(team_member_id, acknowledged_at desc);

alter table public.tn_onboarding_acknowledgements enable row level security;

drop policy if exists tn_onboarding_self_read on public.tn_talent_onboarding;
create policy tn_onboarding_self_read on public.tn_talent_onboarding
for select to authenticated using (
  exists (
    select 1 from public.tn_team_members m
    where m.id = tn_talent_onboarding.team_member_id
      and m.user_id = auth.uid()
      and m.status = 'active'
  )
);

drop policy if exists tn_onboarding_ack_self_read on public.tn_onboarding_acknowledgements;
create policy tn_onboarding_ack_self_read on public.tn_onboarding_acknowledgements
for select to authenticated using (
  exists (
    select 1 from public.tn_team_members m
    where m.id = tn_onboarding_acknowledgements.team_member_id
      and m.user_id = auth.uid()
      and m.status = 'active'
  )
);

drop policy if exists tn_onboarding_ack_self_insert on public.tn_onboarding_acknowledgements;
create policy tn_onboarding_ack_self_insert on public.tn_onboarding_acknowledgements
for insert to authenticated with check (
  exists (
    select 1 from public.tn_team_members m
    where m.id = tn_onboarding_acknowledgements.team_member_id
      and m.user_id = auth.uid()
      and m.status = 'active'
  )
  and item_key in (
    'network_orientation','show_orientation','volunteer_disclosure',
    'editorial_standards','communications_safety','production_readiness'
  )
  and length(trim(document_version)) between 1 and 40
);

drop policy if exists tn_onboarding_ack_manager_read on public.tn_onboarding_acknowledgements;
create policy tn_onboarding_ack_manager_read on public.tn_onboarding_acknowledgements
for select to authenticated using (
  public.tn_has_role(array['network_admin','executive_director','managing_producer','show_producer'])
);

grant select on public.tn_talent_onboarding to authenticated;
grant select, insert on public.tn_onboarding_acknowledgements to authenticated;

-- Replace migration 004's broad team-wide onboarding read policy. Without this drop,
-- permissive RLS policies would OR together and expose every onboarding plan to every member.
drop policy if exists tn_talent_onboarding_team_read on public.tn_talent_onboarding;

-- No UPDATE or DELETE grants/policies: acknowledgements are append-only.
-- This portal records orientation acknowledgements, not an electronic signature
-- or legally binding volunteer agreement. Publish an approved agreement separately
-- before asking contributors to accept one.
