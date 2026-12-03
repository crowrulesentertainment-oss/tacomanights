-- Partner self-service profile editing and in-app notifications.
create table if not exists public.tn_community_partner_notifications (
  id uuid primary key default gen_random_uuid(),
  partner_id uuid references public.tn_community_partners(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  notification_type text not null default 'update',
  title text not null,
  message text not null default '',
  action_url text,
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists tn_cp_notifications_user_idx
  on public.tn_community_partner_notifications(user_id,created_at desc);
alter table public.tn_community_partner_notifications enable row level security;
drop policy if exists "tn cp notifications read own" on public.tn_community_partner_notifications;
create policy "tn cp notifications read own" on public.tn_community_partner_notifications
for select to authenticated using (user_id = (select auth.uid()) or public.tn_is_staff());
drop policy if exists "tn cp notifications update own" on public.tn_community_partner_notifications;
create policy "tn cp notifications update own" on public.tn_community_partner_notifications
for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
drop policy if exists "tn cp staff insert notifications" on public.tn_community_partner_notifications;
create policy "tn cp staff insert notifications" on public.tn_community_partner_notifications
for insert to authenticated with check (public.tn_is_staff());
grant select,update on public.tn_community_partner_notifications to authenticated;
grant insert on public.tn_community_partner_notifications to authenticated;

drop policy if exists "tn cp member update own profile" on public.tn_community_partners;
create policy "tn cp member update own profile" on public.tn_community_partners
for update to authenticated using (public.tn_is_community_partner_member(id))
with check (public.tn_is_community_partner_member(id) and status in ('approved','featured'));

create or replace function public.tn_cp_guard_profile_fields()
returns trigger language plpgsql security invoker set search_path = public
as $$
begin
  if not public.tn_is_staff() and (
    new.id is distinct from old.id
    or new.slug is distinct from old.slug
    or new.organization_name is distinct from old.organization_name
    or new.category is distinct from old.category
    or new.status is distinct from old.status
    or new.is_published is distinct from old.is_published
    or new.featured_until is distinct from old.featured_until
    or new.approved_at is distinct from old.approved_at
    or new.approved_by is distinct from old.approved_by
    or new.created_at is distinct from old.created_at
  ) then
    raise exception 'Only Tacoma Nights staff may change partner identity, approval, or publication settings';
  end if;
  new.updated_at = now();
  return new;
end;
$$;
revoke all on function public.tn_cp_guard_profile_fields() from public, anon;
grant execute on function public.tn_cp_guard_profile_fields() to authenticated;
drop trigger if exists tn_cp_guard_profile_fields on public.tn_community_partners;
create trigger tn_cp_guard_profile_fields before update on public.tn_community_partners
for each row execute function public.tn_cp_guard_profile_fields();

-- Public access is limited to the exact approved logo/cover paths and media attached to published stories.
drop policy if exists "tn cp public approved partner images" on storage.objects;
create policy "tn cp public approved partner images" on storage.objects
for select to anon,authenticated using (
  bucket_id = 'tn-community-partners' and exists (
    select 1 from public.tn_community_partners p
    where p.status in ('approved','featured') and p.is_published
      and (p.logo_path = objects.name or p.cover_path = objects.name)
  )
);
drop policy if exists "tn cp public published story images" on storage.objects;
create policy "tn cp public published story images" on storage.objects
for select to anon,authenticated using (
  bucket_id = 'tn-community-partners' and exists (
    select 1 from public.tn_community_partner_stories s
    join public.tn_community_partners p on p.id=s.partner_id
    where s.status='published' and p.status in ('approved','featured') and p.is_published
      and objects.name = any(s.media_urls)
  )
);
