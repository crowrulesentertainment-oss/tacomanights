-- Tacoma Nights Phase 2.2 — Broadcast-to-archive automation
-- Applied to Supabase project cevylpnoexugwgygvtgu.
-- The public sync action is restricted to discovery only and has a database-enforced cooldown.
-- All producer read/write actions validate a real Supabase user and active tn_memberships role.

create table if not exists public.tn_broadcast_archive (
  id uuid primary key default gen_random_uuid(),
  youtube_video_id text not null unique check (youtube_video_id ~ '^[A-Za-z0-9_-]{11}$'),
  title text not null,
  description text not null default '',
  thumbnail_url text,
  artwork_alt text,
  watch_url text not null,
  published_at timestamptz,
  actual_start_at timestamptz,
  actual_end_at timestamptz,
  matched_episode_id uuid references public.tn_production_episodes(id) on delete set null,
  match_method text not null default 'unmatched' check (match_method in ('unmatched','title_exact','date_nearest','manual')),
  status text not null default 'discovered' check (status in ('discovered','matched','needs_review','approved','published','ignored')),
  generated_description text,
  chapter_outline jsonb not null default '[]'::jsonb,
  producer_notes text,
  content_id uuid references public.tn_content(id) on delete set null,
  raw_youtube jsonb not null default '{}'::jsonb,
  discovered_at timestamptz not null default now(),
  approved_at timestamptz,
  approved_by uuid,
  published_at_archive timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.tn_broadcast_archive add column if not exists artwork_alt text;
create index if not exists tn_broadcast_archive_status_idx on public.tn_broadcast_archive(status, discovered_at desc);
create index if not exists tn_broadcast_archive_episode_idx on public.tn_broadcast_archive(matched_episode_id);
alter table public.tn_broadcast_archive enable row level security;
drop policy if exists "tn broadcast archive staff read" on public.tn_broadcast_archive;
create policy "tn broadcast archive staff read" on public.tn_broadcast_archive
  for select to authenticated using (public.tn_is_staff());
revoke all on public.tn_broadcast_archive from anon, authenticated;
grant select on public.tn_broadcast_archive to authenticated;
grant all on public.tn_broadcast_archive to service_role;

create table if not exists private.tn_broadcast_archive_sync_state (
  id integer primary key check (id = 1),
  last_sync_at timestamptz
);
insert into private.tn_broadcast_archive_sync_state(id,last_sync_at)
values (1,null) on conflict (id) do nothing;
alter table private.tn_broadcast_archive_sync_state enable row level security;
revoke all on private.tn_broadcast_archive_sync_state from public, anon, authenticated, service_role;

create or replace function public.tn_claim_broadcast_archive_sync()
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare v_claimed integer;
begin
  update private.tn_broadcast_archive_sync_state
  set last_sync_at = pg_catalog.now()
  where id = 1 and (last_sync_at is null or last_sync_at < pg_catalog.now() - interval '4 minutes');
  get diagnostics v_claimed = row_count;
  return v_claimed = 1;
end;
$function$;
revoke all on function public.tn_claim_broadcast_archive_sync() from public, anon, authenticated;
grant execute on function public.tn_claim_broadcast_archive_sync() to service_role;

-- Automatic discovery every five minutes. The endpoint only discovers public completed
-- streams whose YouTube title explicitly contains "Tacoma Nights"; it cannot approve or publish.
select cron.unschedule(jobid) from cron.job where jobname='tn-broadcast-archive-sync';
select cron.schedule(
  'tn-broadcast-archive-sync',
  '*/5 * * * *',
  $job$
    select net.http_post(
      url := 'https://cevylpnoexugwgygvtgu.supabase.co/functions/v1/tacoma-nights-broadcast-archive',
      headers := jsonb_build_object('Content-Type','application/json','apikey','sb_publishable_AdfM5y6RqvF3tbvEVzDZSg_JuGTQLD-'),
      body := jsonb_build_object('action','sync'),
      timeout_milliseconds := 20000
    );
  $job$
);
