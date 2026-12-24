-- Tacoma Nights Digital Fan Pass
-- Private member identity card. Segment affiliations reuse tn_segment_fans.
begin;

create sequence if not exists public.tn_fan_pass_number_seq start with 1001;

create table if not exists public.tn_fan_passes (
  user_id uuid primary key references auth.users(id) on delete cascade,
  fan_number bigint not null unique default nextval('public.tn_fan_pass_number_seq'),
  fan_id text unique,
  display_name text not null check (char_length(btrim(display_name)) between 2 and 60),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.tn_set_fan_pass_id()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.fan_id is null or btrim(new.fan_id) = '' then
    new.fan_id := 'TN-' || to_char(new.created_at at time zone 'UTC', 'YYYY') || '-' ||
      lpad(new.fan_number::text, 6, '0');
  end if;
  return new;
end;
$$;

drop trigger if exists tn_fan_pass_assign_id on public.tn_fan_passes;
create trigger tn_fan_pass_assign_id
before insert on public.tn_fan_passes
for each row execute function public.tn_set_fan_pass_id();

create or replace function public.tn_get_or_create_fan_pass()
returns table (
  user_id uuid,
  fan_id text,
  display_name text,
  created_at timestamptz
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_name text;
begin
  if v_user_id is null then
    raise exception 'Sign in to access your Digital Fan Pass';
  end if;

  select nullif(btrim(u.raw_user_meta_data ->> 'display_name'), '')
    into v_name
    from auth.users u
    where u.id = v_user_id;

  insert into public.tn_fan_passes (user_id, display_name)
  values (v_user_id, coalesce(v_name, 'Tacoma Fan'))
  on conflict (user_id) do nothing;

  return query
    select p.user_id, p.fan_id, p.display_name, p.created_at
    from public.tn_fan_passes p
    where p.user_id = v_user_id;
end;
$$;

create or replace function public.tn_update_fan_pass_display_name(p_display_name text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text := btrim(coalesce(p_display_name, ''));
  v_fan_id text;
begin
  if auth.uid() is null then
    raise exception 'Sign in to update your Fan Pass';
  end if;
  if char_length(v_name) < 2 or char_length(v_name) > 60 then
    raise exception 'Fan name must be between 2 and 60 characters';
  end if;

  update public.tn_fan_passes
    set display_name = v_name, updated_at = now()
    where user_id = auth.uid()
    returning fan_id into v_fan_id;

  if v_fan_id is null then
    raise exception 'Create your Fan Pass before updating its name';
  end if;
  return v_fan_id;
end;
$$;

alter table public.tn_fan_passes enable row level security;
revoke all on table public.tn_fan_passes from public, anon, authenticated;
grant select on table public.tn_fan_passes to authenticated;

drop policy if exists "Members read their own Digital Fan Pass" on public.tn_fan_passes;
create policy "Members read their own Digital Fan Pass"
  on public.tn_fan_passes for select to authenticated
  using (user_id = (select auth.uid()));

revoke all on function public.tn_set_fan_pass_id() from public, anon, authenticated;
revoke all on function public.tn_get_or_create_fan_pass() from public, anon;
revoke all on function public.tn_update_fan_pass_display_name(text) from public, anon;
grant execute on function public.tn_get_or_create_fan_pass() to authenticated;
grant execute on function public.tn_update_fan_pass_display_name(text) to authenticated;

comment on table public.tn_fan_passes is
  'Private per-member Tacoma Nights Digital Fan Pass identity. Segment follows remain in tn_segment_fans.';
comment on function public.tn_get_or_create_fan_pass() is
  'Creates or returns the signed-in member’s private Digital Fan Pass.';

commit;
