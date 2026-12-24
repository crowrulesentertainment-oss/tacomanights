-- Tacoma Nights Digital Fan Pass
-- Private member identity card. Segment affiliations reuse tn_segment_fans.
begin;

create table if not exists public.tn_fan_passes (
  user_id uuid primary key references auth.users(id) on delete cascade default auth.uid(),
  fan_number bigint generated always as identity unique not null,
  fan_id text unique,
  display_name text not null check (char_length(btrim(display_name)) between 2 and 60),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.tn_set_fan_pass_fields()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' and (new.fan_id is null or btrim(new.fan_id) = '') then
    new.fan_id := 'TN-' || to_char(new.created_at at time zone 'UTC', 'YYYY') || '-' ||
      lpad(new.fan_number::text, 6, '0');
  end if;
  if tg_op = 'UPDATE' then
    new.updated_at := now();
  end if;
  return new;
end;
$$;

drop trigger if exists tn_fan_pass_fields on public.tn_fan_passes;
create trigger tn_fan_pass_fields
before insert or update on public.tn_fan_passes
for each row execute function public.tn_set_fan_pass_fields();

alter table public.tn_fan_passes enable row level security;
revoke all on table public.tn_fan_passes from public, anon, authenticated;
grant select on table public.tn_fan_passes to authenticated;
grant insert (display_name) on table public.tn_fan_passes to authenticated;
grant update (display_name) on table public.tn_fan_passes to authenticated;

drop policy if exists "Members read their own Digital Fan Pass" on public.tn_fan_passes;
create policy "Members read their own Digital Fan Pass"
  on public.tn_fan_passes for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Members create their own Digital Fan Pass" on public.tn_fan_passes;
create policy "Members create their own Digital Fan Pass"
  on public.tn_fan_passes for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Members update their own Digital Fan Pass name" on public.tn_fan_passes;
create policy "Members update their own Digital Fan Pass name"
  on public.tn_fan_passes for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

revoke all on function public.tn_set_fan_pass_fields() from public, anon, authenticated;

comment on table public.tn_fan_passes is
  'Private per-member Tacoma Nights Digital Fan Pass identity. Segment follows remain in tn_segment_fans.';

commit;
