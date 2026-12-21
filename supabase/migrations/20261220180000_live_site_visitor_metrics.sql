-- Tacoma Nights privacy-minimal live site visitor counts.
-- Apply this migration to the primary Tacoma Nights Supabase project.
create table if not exists public.tn_live_site_visitors (
  visitor_id uuid primary key,
  page_path text not null default '/',
  last_seen_at timestamptz not null default now()
);
create index if not exists tn_live_site_visitors_last_seen_idx
  on public.tn_live_site_visitors(last_seen_at desc);
alter table public.tn_live_site_visitors enable row level security;
revoke all on public.tn_live_site_visitors from anon, authenticated;

create or replace function public.tn_track_site_visit(p_visitor_id uuid, p_page_path text default '/')
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_visitor_id is null then raise exception 'Visitor ID is required'; end if;
  insert into public.tn_live_site_visitors(visitor_id,page_path,last_seen_at)
  values(p_visitor_id,left(coalesce(nullif(p_page_path,''),'/'),240),now())
  on conflict(visitor_id) do update
    set page_path=excluded.page_path,last_seen_at=now();
end;
$$;
revoke all on function public.tn_track_site_visit(uuid,text) from public;
grant execute on function public.tn_track_site_visit(uuid,text) to anon,authenticated;

create or replace function public.tn_get_live_site_visitors()
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer
  from public.tn_live_site_visitors
  where last_seen_at >= now() - interval '5 minutes';
$$;
revoke all on function public.tn_get_live_site_visitors() from public,anon;
grant execute on function public.tn_get_live_site_visitors() to authenticated;

-- Keep the heartbeat table compact by removing stale anonymous browser IDs.
delete from public.tn_live_site_visitors
where last_seen_at < now() - interval '30 days';
