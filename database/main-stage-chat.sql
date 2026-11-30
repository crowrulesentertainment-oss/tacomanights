-- Tacoma Nights Main Stage live chat
-- Run once in Supabase SQL Editor for project cevylpnoexugwgygvtgu.
create table if not exists public.tn_main_stage_chat (
  id bigint generated always as identity primary key,
  display_name text not null,
  message text not null,
  client_id uuid not null,
  created_at timestamptz not null default now(),
  constraint tn_main_stage_chat_name_length check (char_length(btrim(display_name)) between 1 and 32),
  constraint tn_main_stage_chat_message_length check (char_length(btrim(message)) between 1 and 500),
  constraint tn_main_stage_chat_no_links check (message !~* '(https?://|www\\.)')
);

create index if not exists tn_main_stage_chat_created_at_idx
  on public.tn_main_stage_chat (created_at desc);

alter table public.tn_main_stage_chat enable row level security;

grant select, insert on public.tn_main_stage_chat to anon, authenticated;
grant usage, select on sequence public.tn_main_stage_chat_id_seq to anon, authenticated;

drop policy if exists "Anyone can read Main Stage chat" on public.tn_main_stage_chat;
create policy "Anyone can read Main Stage chat"
  on public.tn_main_stage_chat for select
  to anon, authenticated
  using (created_at > now() - interval '7 days');

drop policy if exists "Anyone can post Main Stage chat" on public.tn_main_stage_chat;
create policy "Anyone can post Main Stage chat"
  on public.tn_main_stage_chat for insert
  to anon, authenticated
  with check (
    char_length(btrim(display_name)) between 1 and 32
    and char_length(btrim(message)) between 1 and 500
    and message !~* '(https?://|www\\.)'
    and created_at > now() - interval '1 minute'
  );

-- Enable INSERT events for Supabase Realtime without replacing the existing publication.
do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'tn_main_stage_chat'
  ) then
    alter publication supabase_realtime add table public.tn_main_stage_chat;
  end if;
end $$;
