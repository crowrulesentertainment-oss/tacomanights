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

-- Extend invite analytics with selectable reporting windows and daily trend data.
create or replace function public.tn_get_invite_metrics(p_days integer default 30)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_since timestamptz;
  v_result jsonb;
begin
  if auth.uid() is null or not coalesce(public.tn_is_staff(), false) then
    raise exception 'Production staff access required';
  end if;
  if p_days is not null and (p_days < 0 or p_days > 3650) then
    raise exception 'Reporting window must be between 0 and 3650 days';
  end if;
  v_since := case when coalesce(p_days,0)=0 then null else now() - make_interval(days => p_days) end;

  select jsonb_build_object(
    'days',coalesce(p_days,0),
    'unique_visitors',(
      select count(distinct visitor_id) from public.tn_invite_page_views
      where v_since is null or visited_at >= v_since
    ),
    'page_views',(
      select count(*) from public.tn_invite_page_views
      where v_since is null or visited_at >= v_since
    ),
    'signups',(
      select count(*) from public.tn_invite_signups
      where v_since is null or signed_up_at >= v_since
    ),
    'conversion_rate',case
      when (select count(distinct visitor_id) from public.tn_invite_page_views where v_since is null or visited_at >= v_since)=0 then 0
      else round(100.0 * (select count(*) from public.tn_invite_signups where v_since is null or signed_up_at >= v_since)
        / (select count(distinct visitor_id) from public.tn_invite_page_views where v_since is null or visited_at >= v_since),1)
    end,
    'daily',coalesce((
      select jsonb_agg(jsonb_build_object('day',d.day,'visitors',coalesce(v.visitors,0),'views',coalesce(v.views,0),'signups',coalesce(s.signups,0)) order by d.day)
      from generate_series(
        (current_date - (case when coalesce(p_days,30)=0 then 29 else least(coalesce(p_days,30)-1,89) end))::date,
        current_date,
        interval '1 day'
      ) as d(day)
      left join (
        select visited_at::date as day,count(distinct visitor_id) as visitors,count(*) as views
        from public.tn_invite_page_views
        where visited_at >= current_date - (case when coalesce(p_days,30)=0 then 29 else least(coalesce(p_days,30)-1,89) end)
        group by visited_at::date
      ) v on v.day=d.day::date
      left join (
        select signed_up_at::date as day,count(*) as signups
        from public.tn_invite_signups
        where signed_up_at >= current_date - (case when coalesce(p_days,30)=0 then 29 else least(coalesce(p_days,30)-1,89) end)
        group by signed_up_at::date
      ) s on s.day=d.day::date
    ),'[]'::jsonb)
  ) into v_result;
  return v_result;
end;
$$;
revoke all on function public.tn_get_invite_metrics(integer) from public,anon;
grant execute on function public.tn_get_invite_metrics(integer) to authenticated;
