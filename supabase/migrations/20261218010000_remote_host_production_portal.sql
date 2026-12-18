-- Tacoma Nights Remote Host Portal
-- Target project: tmcdmxolvsawgfnqirmy
-- Uses the existing tn_site_admins allowlist and keeps all production files private.

create table if not exists public.tn_production_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  display_name text not null default 'Remote Host',
  role text not null default 'pending' check (role in ('pending','crew','producer','admin')),
  segment_interests text[] not null default '{}',
  skills text[] not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.tn_production_episodes (
  id uuid primary key default gen_random_uuid(),
  episode_number text not null,
  title text not null,
  topic text,
  premiere_at timestamptz,
  status text not null default 'idea' check (status in ('idea','planning','pre_production','in_production','post_production','scheduled','published')),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);
create table if not exists public.tn_production_assignments (
  id uuid primary key default gen_random_uuid(),
  episode_id uuid not null references public.tn_production_episodes(id) on delete cascade,
  assignee_id uuid not null references public.tn_production_profiles(id) on delete cascade,
  assigned_by uuid not null references auth.users(id),
  title text not null,
  instructions text,
  due_at timestamptz,
  status text not null default 'assigned' check (status in ('assigned','in_progress','submitted','complete','cancelled')),
  public_access_token uuid not null unique default gen_random_uuid(),
  created_at timestamptz not null default now()
);
create table if not exists public.tn_production_uploads (
  id uuid primary key default gen_random_uuid(),
  episode_id uuid not null references public.tn_production_episodes(id) on delete cascade,
  assignment_id uuid references public.tn_production_assignments(id) on delete set null,
  uploader_id uuid not null references auth.users(id),
  title text not null,
  notes text,
  storage_path text not null unique,
  original_filename text not null,
  mime_type text,
  file_size bigint not null default 0 check (file_size >= 0),
  status text not null default 'submitted' check (status in ('submitted','reviewing','approved','revision','rejected')),
  producer_note text,
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);

create index if not exists tn_production_assignments_assignee_created_idx on public.tn_production_assignments(assignee_id,created_at desc);
create index if not exists tn_production_uploads_uploader_created_idx on public.tn_production_uploads(uploader_id,created_at desc);
create index if not exists tn_production_episodes_created_idx on public.tn_production_episodes(created_by,created_at desc);

alter table public.tn_production_profiles enable row level security;
alter table public.tn_production_episodes enable row level security;
alter table public.tn_production_assignments enable row level security;
alter table public.tn_production_uploads enable row level security;

drop policy if exists "production profiles self or admin read" on public.tn_production_profiles;
create policy "production profiles self or admin read" on public.tn_production_profiles for select to authenticated using (id = (select auth.uid()) or public.tn_is_site_admin());
drop policy if exists "production profiles self pending insert" on public.tn_production_profiles;
create policy "production profiles self pending insert" on public.tn_production_profiles for insert to authenticated with check (id = (select auth.uid()) and role = 'pending');
drop policy if exists "production profiles admin update" on public.tn_production_profiles;
create policy "production profiles admin update" on public.tn_production_profiles for update to authenticated using (public.tn_is_site_admin()) with check (public.tn_is_site_admin());

drop policy if exists "production episodes authenticated read" on public.tn_production_episodes;
create policy "production episodes authenticated read" on public.tn_production_episodes for select to authenticated using (true);
drop policy if exists "production episodes admin insert" on public.tn_production_episodes;
create policy "production episodes admin insert" on public.tn_production_episodes for insert to authenticated with check (public.tn_is_site_admin() and created_by = (select auth.uid()));
drop policy if exists "production episodes admin update" on public.tn_production_episodes;
create policy "production episodes admin update" on public.tn_production_episodes for update to authenticated using (public.tn_is_site_admin()) with check (public.tn_is_site_admin());
drop policy if exists "production episodes admin delete" on public.tn_production_episodes;
create policy "production episodes admin delete" on public.tn_production_episodes for delete to authenticated using (public.tn_is_site_admin());

drop policy if exists "production assignments owner or admin read" on public.tn_production_assignments;
create policy "production assignments owner or admin read" on public.tn_production_assignments for select to authenticated using (assignee_id = (select auth.uid()) or public.tn_is_site_admin());
drop policy if exists "production assignments admin insert" on public.tn_production_assignments;
create policy "production assignments admin insert" on public.tn_production_assignments for insert to authenticated with check (public.tn_is_site_admin() and assigned_by = (select auth.uid()));
drop policy if exists "production assignments admin update" on public.tn_production_assignments;
create policy "production assignments admin update" on public.tn_production_assignments for update to authenticated using (public.tn_is_site_admin()) with check (public.tn_is_site_admin());
drop policy if exists "production assignments admin delete" on public.tn_production_assignments;
create policy "production assignments admin delete" on public.tn_production_assignments for delete to authenticated using (public.tn_is_site_admin());

drop policy if exists "production uploads owner or admin read" on public.tn_production_uploads;
create policy "production uploads owner or admin read" on public.tn_production_uploads for select to authenticated using (uploader_id = (select auth.uid()) or public.tn_is_site_admin());
drop policy if exists "production uploads owner insert" on public.tn_production_uploads;
create policy "production uploads owner insert" on public.tn_production_uploads for insert to authenticated with check (
 uploader_id = (select auth.uid()) and exists (
   select 1 from public.tn_production_assignments a
   where a.id = assignment_id and a.assignee_id = (select auth.uid())
     and a.episode_id = tn_production_uploads.episode_id
 )
);
drop policy if exists "production uploads admin update" on public.tn_production_uploads;
create policy "production uploads admin update" on public.tn_production_uploads for update to authenticated using (public.tn_is_site_admin()) with check (public.tn_is_site_admin());

create or replace function public.tn_request_remote_host_account(p_display_name text default 'Remote Host')
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_user uuid := auth.uid();
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 insert into public.tn_production_profiles(id,email,display_name,role)
 values(v_user,coalesce((select email from auth.users where id=v_user),''),left(coalesce(nullif(btrim(p_display_name),''),'Remote Host'),120),case when public.tn_is_site_admin() then 'admin' else 'pending' end)
 on conflict (id) do update
 set role = case when public.tn_is_site_admin() then 'admin' else public.tn_production_profiles.role end,
     updated_at = now();
 return jsonb_build_object('status',case when public.tn_is_site_admin() then 'admin' else 'pending' end);
end;
$$;
revoke all on function public.tn_request_remote_host_account(text) from public;
grant execute on function public.tn_request_remote_host_account(text) to authenticated;

create or replace function public.tn_get_remote_assignment(p_token uuid)
returns jsonb language sql security definer set search_path = ''
as $$
 select jsonb_build_object(
  'id',a.id,'title',a.title,'instructions',a.instructions,'due_at',a.due_at,'status',a.status,
  'host_name',p.display_name,
  'episode',jsonb_build_object('episode_number',e.episode_number,'title',e.title,'topic',e.topic,'premiere_at',e.premiere_at)
 )
 from public.tn_production_assignments a
 join public.tn_production_episodes e on e.id=a.episode_id
 left join public.tn_production_profiles p on p.id=a.assignee_id
 where a.public_access_token=p_token and a.status <> 'cancelled'
 limit 1;
$$;
revoke all on function public.tn_get_remote_assignment(uuid) from public;
grant execute on function public.tn_get_remote_assignment(uuid) to anon, authenticated;

insert into storage.buckets(id,name,public,file_size_limit)
values('tn-production-private','tn-production-private',false,53687091200)
on conflict (id) do update set public=false,file_size_limit=excluded.file_size_limit;
drop policy if exists "production files owner upload" on storage.objects;
create policy "production files owner upload" on storage.objects for insert to authenticated with check (
 bucket_id='tn-production-private' and (storage.foldername(name))[1]=(select auth.uid())::text
);
drop policy if exists "production files owner or admin read" on storage.objects;
create policy "production files owner or admin read" on storage.objects for select to authenticated using (
 bucket_id='tn-production-private' and ((storage.foldername(name))[1]=(select auth.uid())::text or public.tn_is_site_admin())
);
drop policy if exists "production files owner delete or admin" on storage.objects;
create policy "production files owner delete or admin" on storage.objects for delete to authenticated using (
 bucket_id='tn-production-private' and ((storage.foldername(name))[1]=(select auth.uid())::text or public.tn_is_site_admin())
);

grant select, insert, update on public.tn_production_profiles to authenticated;
grant select on public.tn_production_episodes to authenticated;
grant insert, update, delete on public.tn_production_episodes to authenticated;
grant select, insert, update, delete on public.tn_production_assignments to authenticated;
grant select, insert, update on public.tn_production_uploads to authenticated;
