-- Tacoma Nights Phase 2.3 — Transcript-driven post-production
-- Applied to Supabase project cevylpnoexugwgygvtgu.
-- Reuses tn_broadcast_archive; no duplicate episode or segment tables.

alter table public.tn_broadcast_archive
  add column if not exists transcript_text text,
  add column if not exists transcript_source text,
  add column if not exists transcript_updated_at timestamptz,
  add column if not exists editorial_summary text,
  add column if not exists clip_recommendations jsonb not null default '[]'::jsonb,
  add column if not exists social_copy jsonb not null default '[]'::jsonb;

-- Transcript and generated post-production suggestions remain private on the archive
-- intake row. Existing RLS policy continues to limit SELECT to authenticated staff.
-- Public tn_content publication intentionally does not copy the raw transcript.
