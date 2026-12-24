-- Replace the SECURITY DEFINER fan-count view with a public aggregate cache.
-- The source fan registry remains private to each member under its existing RLS.
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

drop view if exists public.tn_segment_fan_counts;

create table public.tn_segment_fan_counts (
  segment_key text primary key,
  fan_count integer not null default 0 check (fan_count >= 0)
);

alter table public.tn_segment_fan_counts enable row level security;
revoke all on table public.tn_segment_fan_counts from public, anon, authenticated;
grant select on table public.tn_segment_fan_counts to anon, authenticated;

create policy "Public can read aggregate segment fan counts"
  on public.tn_segment_fan_counts
  for select
  to anon, authenticated
  using (true);

insert into public.tn_segment_fan_counts (segment_key, fan_count)
select segment_key, count(*)::integer
from public.tn_segment_fans
group by segment_key;

create or replace function private.tn_sync_segment_fan_counts()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    insert into public.tn_segment_fan_counts (segment_key, fan_count)
    values (new.segment_key, 1)
    on conflict (segment_key) do update
      set fan_count = public.tn_segment_fan_counts.fan_count + 1;
    return new;
  elsif tg_op = 'DELETE' then
    update public.tn_segment_fan_counts
      set fan_count = greatest(fan_count - 1, 0)
      where segment_key = old.segment_key;
    return old;
  elsif tg_op = 'UPDATE' then
    if old.segment_key is distinct from new.segment_key then
      update public.tn_segment_fan_counts
        set fan_count = greatest(fan_count - 1, 0)
        where segment_key = old.segment_key;

      insert into public.tn_segment_fan_counts (segment_key, fan_count)
      values (new.segment_key, 1)
      on conflict (segment_key) do update
        set fan_count = public.tn_segment_fan_counts.fan_count + 1;
    end if;
    return new;
  end if;
  return null;
end;
$$;

revoke all on function private.tn_sync_segment_fan_counts() from public, anon, authenticated;

drop trigger if exists tn_sync_segment_fan_counts on public.tn_segment_fans;
create trigger tn_sync_segment_fan_counts
  after insert or delete or update of segment_key
  on public.tn_segment_fans
  for each row
  execute function private.tn_sync_segment_fan_counts();

comment on table public.tn_segment_fan_counts is
  'Public aggregate fan counts only; individual fan identities remain protected by tn_segment_fans RLS.';
