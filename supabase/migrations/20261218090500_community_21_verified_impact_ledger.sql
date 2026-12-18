create table if not exists public.community_impact_entries (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null check (char_length(btrim(title)) between 4 and 140),
  description text not null default '' check (char_length(description) <= 2000),
  hours numeric(6,2) not null check (hours > 0 and hours <= 24),
  service_date date not null,
  evidence_url text,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  review_note text not null default '' check (char_length(review_note) <= 1000),
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint community_impact_evidence_url_check
    check (evidence_url is null or evidence_url ~* '^https?://')
);

create index if not exists community_impact_entries_user_date_idx
  on public.community_impact_entries (user_id, service_date desc);
create index if not exists community_impact_entries_review_idx
  on public.community_impact_entries (status, created_at desc);

alter table public.community_impact_entries enable row level security;
revoke all on public.community_impact_entries from public, anon;
grant select, insert, update on public.community_impact_entries to authenticated;

drop policy if exists "Members read own impact entries or admins read all" on public.community_impact_entries;
create policy "Members read own impact entries or admins read all"
  on public.community_impact_entries for select to authenticated
  using ((select auth.uid()) = user_id or (select public.crowrules_is_admin()));

drop policy if exists "Members submit own pending impact entries" on public.community_impact_entries;
create policy "Members submit own pending impact entries"
  on public.community_impact_entries for insert to authenticated
  with check ((select auth.uid()) = user_id and status = 'pending'
    and reviewed_by is null and reviewed_at is null);

drop policy if exists "Members edit own pending impact entries" on public.community_impact_entries;
create policy "Members edit own pending impact entries"
  on public.community_impact_entries for update to authenticated
  using ((select auth.uid()) = user_id and status = 'pending')
  with check ((select auth.uid()) = user_id and status = 'pending'
    and reviewed_by is null and reviewed_at is null);

drop policy if exists "Admins review impact entries" on public.community_impact_entries;
create policy "Admins review impact entries"
  on public.community_impact_entries for update to authenticated
  using ((select public.crowrules_is_admin()))
  with check ((select public.crowrules_is_admin()));

create or replace function public.community_impact_set_review_metadata()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  if new.status is distinct from old.status then
    if new.status in ('approved','rejected') then
      new.reviewed_by := auth.uid();
      new.reviewed_at := now();
    else
      new.reviewed_by := null;
      new.reviewed_at := null;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists community_impact_review_metadata on public.community_impact_entries;
create trigger community_impact_review_metadata
before update on public.community_impact_entries
for each row execute function public.community_impact_set_review_metadata();

comment on table public.community_impact_entries is
  'Private member-submitted community service and impact records. Approved records remain visible only to their owner and administrators.';
