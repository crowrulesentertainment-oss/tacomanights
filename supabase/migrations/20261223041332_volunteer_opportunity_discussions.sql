create table if not exists public.volunteer_opportunity_messages (
  id uuid primary key default gen_random_uuid(),
  signup_id uuid not null references public.volunteer_signups(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 4000),
  created_at timestamptz not null default now()
);
create index if not exists volunteer_opportunity_messages_signup_created_idx
  on public.volunteer_opportunity_messages (signup_id, created_at);
alter table public.volunteer_opportunity_messages enable row level security;
grant select, insert on public.volunteer_opportunity_messages to authenticated;
drop policy if exists volunteer_opportunity_messages_read on public.volunteer_opportunity_messages;
create policy volunteer_opportunity_messages_read
on public.volunteer_opportunity_messages for select to authenticated
using (
  sender_id = (select auth.uid())
  or exists (
    select 1 from public.volunteer_signups s
    join public.volunteer_opportunities o on o.id = s.opportunity_id
    where s.id = signup_id
      and (
        s.user_id = (select auth.uid())
        or o.created_by = (select auth.uid())
        or (o.organization_id is not null and private.is_org_manager(o.organization_id))
      )
  )
);
drop policy if exists volunteer_opportunity_messages_insert on public.volunteer_opportunity_messages;
create policy volunteer_opportunity_messages_insert
on public.volunteer_opportunity_messages for insert to authenticated
with check (
  sender_id = (select auth.uid())
  and exists (
    select 1 from public.volunteer_signups s
    join public.volunteer_opportunities o on o.id = s.opportunity_id
    where s.id = signup_id
      and (
        s.user_id = (select auth.uid())
        or o.created_by = (select auth.uid())
        or (o.organization_id is not null and private.is_org_manager(o.organization_id))
      )
  )
);