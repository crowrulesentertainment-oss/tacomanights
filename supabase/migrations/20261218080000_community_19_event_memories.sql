create table if not exists public.community_event_memories (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.community_events(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  photo_url text check (photo_url is null or (char_length(photo_url) <= 1000 and photo_url ~ '^https://')),
  is_featured boolean not null default false,
  status text not null default 'published' check (status in ('published','hidden')),
  created_at timestamptz not null default now()
);
create index if not exists community_event_memories_event_created_idx
  on public.community_event_memories(event_id, is_featured desc, created_at desc);
create table if not exists public.community_event_memory_reactions (
  memory_id uuid not null references public.community_event_memories(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (memory_id,user_id)
);
create index if not exists community_event_memory_reactions_memory_idx
  on public.community_event_memory_reactions(memory_id);
alter table public.community_event_memories enable row level security;
alter table public.community_event_memory_reactions enable row level security;
revoke all on public.community_event_memories from anon, public;
revoke all on public.community_event_memory_reactions from anon, public;
grant select on public.community_event_memories to anon, authenticated;
grant insert, update, delete on public.community_event_memories to authenticated;
grant select on public.community_event_memory_reactions to anon, authenticated;
grant insert, delete on public.community_event_memory_reactions to authenticated;
drop policy if exists "Visible event memories" on public.community_event_memories;
create policy "Visible event memories" on public.community_event_memories
for select to anon, authenticated using (
  user_id = (select auth.uid())
  or exists (select 1 from public.community_events e where e.id = event_id and e.host_id = (select auth.uid()))
  or (
    status = 'published'
    and exists (
      select 1 from public.community_events e
      where e.id = event_id and e.status = 'published' and e.is_published = true
        and (
          (e.visibility = 'public' and e.circle_id is null)
          or (e.visibility = 'members' and (select auth.uid()) is not null and private.crowspace_is_circle_member(e.circle_id))
        )
    )
  )
);
drop policy if exists "Checked-in attendees share event memories" on public.community_event_memories;
create policy "Checked-in attendees share event memories" on public.community_event_memories
for insert to authenticated with check (
  user_id = (select auth.uid()) and status = 'published' and is_featured = false
  and exists (
    select 1 from public.community_events e
    where e.id = event_id and e.status = 'published' and e.is_published = true
      and coalesce(e.ends_at,e.starts_at) < now()
      and (
        e.host_id = (select auth.uid())
        or exists (select 1 from public.community_event_checkins c where c.event_id = e.id and c.user_id = (select auth.uid()))
      )
  )
);
drop policy if exists "Event hosts moderate memories" on public.community_event_memories;
create policy "Event hosts moderate memories" on public.community_event_memories
for update to authenticated using (
  exists (select 1 from public.community_events e where e.id = event_id and e.host_id = (select auth.uid()))
) with check (
  exists (select 1 from public.community_events e where e.id = event_id and e.host_id = (select auth.uid()))
);
drop policy if exists "Authors or hosts remove memories" on public.community_event_memories;
create policy "Authors or hosts remove memories" on public.community_event_memories
for delete to authenticated using (
  user_id = (select auth.uid())
  or exists (select 1 from public.community_events e where e.id = event_id and e.host_id = (select auth.uid()))
);
drop policy if exists "Read reactions on visible memories" on public.community_event_memory_reactions;
create policy "Read reactions on visible memories" on public.community_event_memory_reactions
for select to anon, authenticated using (
  exists (select 1 from public.community_event_memories m where m.id = memory_id and m.status = 'published')
);
drop policy if exists "Members celebrate event memories" on public.community_event_memory_reactions;
create policy "Members celebrate event memories" on public.community_event_memory_reactions
for insert to authenticated with check (
  user_id = (select auth.uid())
  and exists (
    select 1 from public.community_event_memories m
    join public.community_events e on e.id = m.event_id
    where m.id = memory_id and m.status = 'published'
      and coalesce(e.ends_at,e.starts_at) < now()
  )
);
drop policy if exists "Members remove own memory reactions" on public.community_event_memory_reactions;
create policy "Members remove own memory reactions" on public.community_event_memory_reactions
for delete to authenticated using (user_id = (select auth.uid()));
