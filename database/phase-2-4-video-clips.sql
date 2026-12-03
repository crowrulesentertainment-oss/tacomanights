-- Phase 2.4 — Tacoma Nights Clip Studio
-- Apply to Supabase project cevylpnoexugwgygvtgu.
-- Private source and output media remain in tn-production-private.
create table if not exists public.tn_clip_projects (
 id uuid primary key default gen_random_uuid(),
 source_archive_id uuid references public.tn_broadcast_archive(id) on delete set null,
 source_bucket text not null default 'tn-production-private',
 source_path text not null,
 source_filename text,
 source_duration_seconds numeric(10,3),
 in_seconds numeric(10,3) not null,
 out_seconds numeric(10,3) not null,
 aspect_ratio text not null default '9:16' check (aspect_ratio in ('9:16','1:1','16:9')),
 title text not null,
 hook text,
 caption_bucket text,
 caption_path text,
 captions_enabled boolean not null default true,
 lower_third_text text,
 intro_enabled boolean not null default true,
 outro_enabled boolean not null default true,
 social_posts jsonb not null default '[]'::jsonb,
 scheduled_at timestamptz,
 status text not null default 'draft' check (status in ('draft','queued','rendering','needs_review','approved','scheduled','published','failed','cancelled')),
 output_bucket text,
 output_path text,
 render_error text,
 render_attempts integer not null default 0,
 created_by uuid not null references auth.users(id) on delete restrict,
 approved_by uuid references auth.users(id) on delete set null,
 approved_at timestamptz,
 published_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint tn_clip_valid_range check (in_seconds >= 0 and out_seconds > in_seconds and out_seconds-in_seconds <= 600),
 constraint tn_clip_title_length check (char_length(title) between 3 and 180),
 constraint tn_clip_social_posts_array check (jsonb_typeof(social_posts) = 'array')
);
alter table public.tn_clip_projects add column if not exists next_attempt_at timestamptz;
create index if not exists tn_clip_projects_queue_idx on public.tn_clip_projects(status,next_attempt_at,created_at) where status in ('queued','rendering');
create index if not exists tn_clip_projects_creator_idx on public.tn_clip_projects(created_by,created_at desc);
alter table public.tn_clip_projects enable row level security;
drop policy if exists "tn clip staff read" on public.tn_clip_projects;
create policy "tn clip staff read" on public.tn_clip_projects for select to authenticated using (public.tn_is_staff());
drop policy if exists "tn clip staff insert" on public.tn_clip_projects;
create policy "tn clip staff insert" on public.tn_clip_projects for insert to authenticated with check (public.tn_is_staff() and created_by=(select auth.uid()));
drop policy if exists "tn clip staff update" on public.tn_clip_projects;
create policy "tn clip staff update" on public.tn_clip_projects for update to authenticated using (public.tn_is_staff()) with check (public.tn_is_staff());
grant select,insert,update on public.tn_clip_projects to authenticated;
grant select,update on public.tn_clip_projects to service_role;
create schema if not exists private;
create or replace function private.tn_claim_clip_project()
returns setof public.tn_clip_projects language plpgsql security definer set search_path=''
as $$
begin
 return query with candidate as (
  select id from public.tn_clip_projects where status='queued' and (next_attempt_at is null or next_attempt_at<=now()) order by coalesce(next_attempt_at,created_at),created_at for update skip locked limit 1
 ) update public.tn_clip_projects p set status='rendering',render_error=null,render_attempts=render_attempts+1,updated_at=now()
 from candidate c where p.id=c.id returning p.*;
end; $$;
grant usage on schema private to service_role;
revoke all on function private.tn_claim_clip_project() from public,anon,authenticated;
grant execute on function private.tn_claim_clip_project() to service_role;
