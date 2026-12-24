-- Golden Crow Awards public editorial and ceremony operations.
-- Additive migration: existing seasons, nominations, judging, votes and results remain unchanged.
create table if not exists public.community_golden_crow_content(
 id uuid primary key default gen_random_uuid(),
 award_year integer references public.community_golden_crow_seasons(award_year) on delete set null,
 content_type text not null check(content_type in('announcement','news','presenter','performer','sponsor','faq','red_carpet','ceremony_feature')),
 title text not null check(char_length(btrim(title)) between 3 and 160),
 slug text,
 summary text not null default '',
 body text not null default '',
 image_url text,
 link_url text,
 sort_order integer not null default 100,
 status text not null default 'draft' check(status in('draft','published','archived')),
 publish_at timestamptz,
 created_by uuid not null default auth.uid() references auth.users(id),
 updated_by uuid references auth.users(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index if not exists community_golden_crow_content_public_idx
 on public.community_golden_crow_content(content_type,status,award_year,sort_order,publish_at);
create unique index if not exists community_golden_crow_content_slug_unique
 on public.community_golden_crow_content(slug) where slug is not null and btrim(slug)<>'';

create table if not exists public.community_golden_crow_ceremony_schedule(
 id uuid primary key default gen_random_uuid(),
 award_year integer not null references public.community_golden_crow_seasons(award_year) on delete cascade,
 starts_at timestamptz not null,
 title text not null check(char_length(btrim(title)) between 3 and 160),
 segment_type text not null default 'program' check(segment_type in('doors','red_carpet','opening','presentation','performance','tribute','intermission','closing','program')),
 presenter text not null default '',
 description text not null default '',
 media_url text,
 sort_order integer not null default 100,
 status text not null default 'planned' check(status in('planned','confirmed','completed','cancelled')),
 created_by uuid not null default auth.uid() references auth.users(id),
 updated_by uuid references auth.users(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index if not exists community_golden_crow_ceremony_schedule_idx
 on public.community_golden_crow_ceremony_schedule(award_year,status,starts_at,sort_order);

alter table public.community_golden_crow_content enable row level security;
alter table public.community_golden_crow_ceremony_schedule enable row level security;

drop policy if exists golden_crow_content_public_read on public.community_golden_crow_content;
create policy golden_crow_content_public_read on public.community_golden_crow_content
 for select to anon,authenticated using(status='published' and (publish_at is null or publish_at<=now()));
drop policy if exists golden_crow_content_admin_manage on public.community_golden_crow_content;
create policy golden_crow_content_admin_manage on public.community_golden_crow_content
 for all to authenticated using(public.tn_is_admin()) with check(public.tn_is_admin());

drop policy if exists golden_crow_ceremony_public_read on public.community_golden_crow_ceremony_schedule;
create policy golden_crow_ceremony_public_read on public.community_golden_crow_ceremony_schedule
 for select to anon,authenticated using(status in('confirmed','completed'));
drop policy if exists golden_crow_ceremony_admin_manage on public.community_golden_crow_ceremony_schedule;
create policy golden_crow_ceremony_admin_manage on public.community_golden_crow_ceremony_schedule
 for all to authenticated using(public.tn_is_admin()) with check(public.tn_is_admin());

grant select on public.community_golden_crow_content,public.community_golden_crow_ceremony_schedule to anon,authenticated;
grant insert,update,delete on public.community_golden_crow_content,public.community_golden_crow_ceremony_schedule to authenticated;
