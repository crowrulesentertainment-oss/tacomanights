create table if not exists public.community_event_checkins (
  event_id uuid not null references public.community_events(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  checked_in_by uuid not null references auth.users(id),
  checked_in_at timestamptz not null default now(),
  constraint community_event_checkins_pkey primary key (event_id, user_id)
);

create index if not exists community_event_checkins_event_checked_idx
  on public.community_event_checkins (event_id, checked_in_at);

alter table public.community_event_checkins enable row level security;

drop policy if exists "Event hosts read check-ins" on public.community_event_checkins;
create policy "Event hosts read check-ins"
  on public.community_event_checkins for select to authenticated
  using (exists (
    select 1 from public.community_events e
    where e.id = community_event_checkins.event_id
      and e.host_id = (select auth.uid())
  ));

drop policy if exists "Event hosts create check-ins" on public.community_event_checkins;
create policy "Event hosts create check-ins"
  on public.community_event_checkins for insert to authenticated
  with check (
    checked_in_by = (select auth.uid())
    and exists (
      select 1 from public.community_events e
      where e.id = community_event_checkins.event_id
        and e.host_id = (select auth.uid())
    )
  );

drop policy if exists "Event hosts remove check-ins" on public.community_event_checkins;
create policy "Event hosts remove check-ins"
  on public.community_event_checkins for delete to authenticated
  using (exists (
    select 1 from public.community_events e
    where e.id = community_event_checkins.event_id
      and e.host_id = (select auth.uid())
  ));

grant select, insert, delete on public.community_event_checkins to authenticated;
grant all on public.community_event_checkins to service_role;