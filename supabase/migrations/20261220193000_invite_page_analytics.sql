-- Tacoma Nights invitation-page analytics.
-- Apply to the primary Tacoma Nights Supabase project (tmcdmxolvsawgfnqirmy).

create table if not exists public.tn_invite_page_views (
  id uuid primary key default gen_random_uuid(),
  visitor_id uuid not null,
  visited_at timestamptz not null default now()
);
create index if not exists tn_invite_page_views_visited_at_idx
  on public.tn_invite_page_views(visited_at desc);
create index if not exists tn_invite_page_views_visitor_id_idx
  on public.tn_invite_page_views(visitor_id);
alter table public.tn_invite_page_views enable row level security;
grant insert on public.tn_invite_page_views to anon, authenticated;
create policy "Anyone can record an invite page view"
  on public.tn_invite_page_views for insert
  to anon, authenticated
  with check (visitor_id is not null);

create or replace function public.tn_track_invite_visit(p_visitor_id uuid)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if p_visitor_id is null then raise exception 'Visitor ID is required'; end if;
  insert into public.tn_invite_page_views(visitor_id) values(p_visitor_id);
end;
$$;
revoke all on function public.tn_track_invite_visit(uuid) from public;
grant execute on function public.tn_track_invite_visit(uuid) to anon, authenticated;

create table if not exists public.tn_invite_signups (
  user_id uuid primary key references auth.users(id) on delete cascade,
  signed_up_at timestamptz not null default now()
);
alter table public.tn_invite_signups enable row level security;
revoke all on public.tn_invite_signups from anon, authenticated;

create or replace function public.tn_record_invite_signup()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.raw_user_meta_data->>'tn_signup_source' = 'invite.html' then
    insert into public.tn_invite_signups(user_id)
    values(new.id)
    on conflict(user_id) do nothing;
  end if;
  return new;
end;
$$;
revoke all on function public.tn_record_invite_signup() from public, anon, authenticated;
drop trigger if exists tn_record_invite_signup_after_auth_insert on auth.users;
create trigger tn_record_invite_signup_after_auth_insert
after insert on auth.users
for each row execute function public.tn_record_invite_signup();

create or replace function public.tn_get_invite_metrics()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not coalesce(public.tn_is_staff(), false) then
    raise exception 'Production staff access required';
  end if;
  return jsonb_build_object(
    'unique_visitors',(select count(distinct visitor_id) from public.tn_invite_page_views),
    'page_views',(select count(*) from public.tn_invite_page_views),
    'signups',(select count(*) from public.tn_invite_signups)
  );
end;
$$;
revoke all on function public.tn_get_invite_metrics() from public, anon;
grant execute on function public.tn_get_invite_metrics() to authenticated;
