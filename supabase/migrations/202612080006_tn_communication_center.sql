-- Tacoma Nights Communication Center
-- Apply after reviewed migrations 001–005. This migration is committed for review only.
-- Messages and conversations are private to their explicit participants.

alter table public.tn_team_members
  add column if not exists requires_supervised_communication boolean not null default false;

-- Active roster is visible only to coordinators who can create and manage conversations.
drop policy if exists tn_team_members_coordinator_roster_read on public.tn_team_members;
create policy tn_team_members_coordinator_roster_read on public.tn_team_members
for select to authenticated using (
  status = 'active' and public.tn_has_role(array[
    'network_admin','executive_director','managing_producer','show_producer',
    'community_manager'
  ])
);

create table if not exists public.tn_conversations (
  id uuid primary key default gen_random_uuid(),
  title text not null check (length(trim(title)) between 1 and 160),
  kind text not null check (kind in ('direct','group','episode','announcement')),
  episode_id uuid references public.tn_episodes(id) on delete set null,
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  check ((kind = 'episode' and episode_id is not null) or (kind <> 'episode' and episode_id is null))
);

create table if not exists public.tn_conversation_members (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.tn_conversations(id) on delete cascade,
  team_member_id uuid not null references public.tn_team_members(id) on delete cascade,
  added_by uuid not null references auth.users(id) on delete restrict,
  guardian_verified_at timestamptz,
  created_at timestamptz not null default now(),
  unique(conversation_id, team_member_id)
);

create table if not exists public.tn_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.tn_conversations(id) on delete cascade,
  sender_team_member_id uuid not null references public.tn_team_members(id) on delete restrict,
  body text not null check (length(trim(body)) between 1 and 10000),
  created_at timestamptz not null default now()
);

create table if not exists public.tn_message_reads (
  id uuid primary key default gen_random_uuid(),
  message_id uuid not null references public.tn_messages(id) on delete cascade,
  read_by_team_member_id uuid not null references public.tn_team_members(id) on delete cascade,
  read_at timestamptz not null default now(),
  unique(message_id, read_by_team_member_id)
);

create index if not exists tn_conversations_created_idx on public.tn_conversations(created_at desc);
create index if not exists tn_conversation_members_member_idx on public.tn_conversation_members(team_member_id, conversation_id);
create index if not exists tn_messages_conversation_idx on public.tn_messages(conversation_id, created_at);
create index if not exists tn_message_reads_message_idx on public.tn_message_reads(message_id);

create or replace function public.tn_is_conversation_member(p_conversation_id uuid)
returns boolean language sql stable security definer
set search_path = public, auth set row_security = off
as $fn$
  select exists (
    select 1 from public.tn_conversation_members cm
    join public.tn_team_members tm on tm.id = cm.team_member_id
    where cm.conversation_id = p_conversation_id
      and tm.user_id = auth.uid() and tm.status = 'active'
  );
$fn$;

create or replace function public.tn_is_conversation_creator(p_conversation_id uuid)
returns boolean language sql stable security definer
set search_path = public, auth set row_security = off
as $fn$
  select exists (
    select 1 from public.tn_conversations c
    where c.id = p_conversation_id and c.created_by = auth.uid()
  );
$fn$;

grant execute on function public.tn_is_conversation_member(uuid) to authenticated;
grant execute on function public.tn_is_conversation_creator(uuid) to authenticated;

create or replace function public.tn_can_add_conversation_member(
  p_conversation_id uuid,
  p_team_member_id uuid,
  p_guardian_verified_at timestamptz
)
returns boolean language sql stable security definer
set search_path = public, auth set row_security = off
as $fn$
  select exists (
    select 1
    from public.tn_conversations c
    join public.tn_team_members target on target.id = p_team_member_id
    where c.id = p_conversation_id
      and c.created_by = auth.uid()
      and (
        not target.requires_supervised_communication
        or (
          c.kind in ('group','episode','announcement')
          and p_guardian_verified_at is not null
        )
      )
  );
$fn$;
grant execute on function public.tn_can_add_conversation_member(uuid,uuid,timestamptz) to authenticated;

alter table public.tn_conversations enable row level security;
alter table public.tn_conversation_members enable row level security;
alter table public.tn_messages enable row level security;
alter table public.tn_message_reads enable row level security;

-- A conversation is visible only to its participants.
drop policy if exists tn_conversations_participant_read on public.tn_conversations;
create policy tn_conversations_participant_read on public.tn_conversations
for select to authenticated using (
  public.tn_is_conversation_member(tn_conversations.id)
);

drop policy if exists tn_conversations_creator_read on public.tn_conversations;
create policy tn_conversations_creator_read on public.tn_conversations
for select to authenticated using (
  created_by = auth.uid()
  and public.tn_has_role(array[
    'network_admin','executive_director','managing_producer','show_producer','community_manager'
  ])
);

-- Only authorized coordinators can create a conversation.
drop policy if exists tn_conversations_coordinator_create on public.tn_conversations;
create policy tn_conversations_coordinator_create on public.tn_conversations
for insert to authenticated with check (
  created_by = auth.uid()
  and public.tn_has_role(array[
    'network_admin','executive_director','managing_producer','show_producer','community_manager'
  ])
);

drop policy if exists tn_team_members_shared_conversation_read on public.tn_team_members;
create policy tn_team_members_shared_conversation_read on public.tn_team_members
for select to authenticated using (
  exists (
    select 1 from public.tn_conversation_members cm
    where cm.team_member_id = tn_team_members.id
      and public.tn_is_conversation_member(cm.conversation_id)
  )
);

-- Participants can see only the membership roster of conversations they belong to.
drop policy if exists tn_conversation_members_participant_read on public.tn_conversation_members;
create policy tn_conversation_members_participant_read on public.tn_conversation_members
for select to authenticated using (
  public.tn_is_conversation_member(tn_conversation_members.conversation_id)
);

-- Coordinator-created membership only. A member flagged for supervised communication
-- may only be added to a group/episode/announcement conversation after a coordinator
-- has verified the guardian communication/consent process outside this messaging tool.
drop policy if exists tn_conversation_members_coordinator_add on public.tn_conversation_members;
create policy tn_conversation_members_coordinator_add on public.tn_conversation_members
for insert to authenticated with check (
  added_by = auth.uid()
  and public.tn_has_role(array[
    'network_admin','executive_director','managing_producer','show_producer','community_manager'
  ])
  and public.tn_can_add_conversation_member(
    tn_conversation_members.conversation_id,
    tn_conversation_members.team_member_id,
    tn_conversation_members.guardian_verified_at
  )
  );

-- Messages are readable by conversation participants. Sender identity must map to
-- the authenticated active member. Message bodies are immutable after insertion.
drop policy if exists tn_messages_participant_read on public.tn_messages;
create policy tn_messages_participant_read on public.tn_messages
for select to authenticated using (
  public.tn_is_conversation_member(tn_messages.conversation_id)
);

drop policy if exists tn_messages_participant_send on public.tn_messages;
create policy tn_messages_participant_send on public.tn_messages
for insert to authenticated with check (
  exists (
    select 1 from public.tn_team_members sender
    where sender.id = tn_messages.sender_team_member_id
      and sender.user_id = auth.uid() and sender.status = 'active'
  )
  and exists (
    select 1 from public.tn_conversation_members cm
    where cm.conversation_id = tn_messages.conversation_id
      and cm.team_member_id = tn_messages.sender_team_member_id
  )
  and length(trim(body)) between 1 and 10000
);

-- Read receipts are append-only and can only be created by the member who read it.
drop policy if exists tn_message_reads_participant_read on public.tn_message_reads;
create policy tn_message_reads_participant_read on public.tn_message_reads
for select to authenticated using (
  exists (
    select 1 from public.tn_team_members reader
    where reader.id = tn_message_reads.read_by_team_member_id
      and reader.user_id = auth.uid() and reader.status = 'active'
  )
  or exists (select 1 from public.tn_messages msg where msg.id = tn_message_reads.message_id and public.tn_is_conversation_member(msg.conversation_id))
);

drop policy if exists tn_message_reads_self_insert on public.tn_message_reads;
create policy tn_message_reads_self_insert on public.tn_message_reads
for insert to authenticated with check (
  exists (
    select 1 from public.tn_team_members reader
    where reader.id = tn_message_reads.read_by_team_member_id
      and reader.user_id = auth.uid() and reader.status = 'active'
  )
  and exists (select 1 from public.tn_messages msg where msg.id = tn_message_reads.message_id and public.tn_is_conversation_member(msg.conversation_id))
);

grant select, insert on public.tn_conversations to authenticated;
grant select, insert on public.tn_conversation_members to authenticated;
grant select, insert on public.tn_messages to authenticated;
grant select, insert on public.tn_message_reads to authenticated;

-- No update/delete policies or grants: conversation membership, message content and
-- read receipts are append-only in this first release. Managers can create new threads.
-- Never put private meeting links, guardian contact details, passwords or sensitive
-- personal information in message bodies. Guardian verification is managed separately.
