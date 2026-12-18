-- Tacoma Nights Mission Control: primary-project admin access, homepage sections,
-- homepage ticker content, and privileged contact inbox access.
create table if not exists public.tn_site_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  granted_by uuid references auth.users(id)
);
insert into public.tn_site_admins(user_id)
values ('dd6efd8a-b18c-42ea-b28d-8789c9f3b172')
on conflict (user_id) do nothing;

create or replace function public.tn_is_site_admin()
returns boolean language sql stable security definer
set search_path = public, auth
as $$ select exists(select 1 from public.tn_site_admins a where a.user_id = auth.uid()); $$;
revoke all on function public.tn_is_site_admin() from public;
grant execute on function public.tn_is_site_admin() to authenticated;

create or replace function public.tn_is_staff()
returns boolean language sql stable security definer
set search_path = public, auth
as $$ select public.tn_is_site_admin(); $$;
create or replace function public.tn_is_admin()
returns boolean language sql stable security definer
set search_path = public, auth
as $$ select public.tn_is_site_admin(); $$;
revoke all on function public.tn_is_staff() from public;
revoke all on function public.tn_is_admin() from public;
grant execute on function public.tn_is_staff() to authenticated;
grant execute on function public.tn_is_admin() to authenticated;

alter table public.tn_site_admins enable row level security;
revoke all on public.tn_site_admins from anon, authenticated;

create table if not exists public.tn_homepage_sections (
  id uuid primary key default gen_random_uuid(),
  section_key text not null unique check (section_key ~ '^[a-z0-9-]{2,80}$'),
  title text not null check (char_length(btrim(title)) between 2 and 120),
  eyebrow text,
  description text,
  body text,
  layout text not null default 'standard' check (layout in ('standard','wide','cards','feature','banner','split','grid')),
  image_url text,
  link_url text,
  sort_order integer not null default 0,
  is_enabled boolean not null default true,
  updated_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.tn_homepage_sections enable row level security;
drop policy if exists "Public can read enabled homepage sections" on public.tn_homepage_sections;
create policy "Public can read enabled homepage sections" on public.tn_homepage_sections
for select to anon, authenticated using (is_enabled = true);
drop policy if exists "Site admins manage homepage sections" on public.tn_homepage_sections;
create policy "Site admins manage homepage sections" on public.tn_homepage_sections
for all to authenticated using (public.tn_is_site_admin()) with check (public.tn_is_site_admin());
grant select on public.tn_homepage_sections to anon, authenticated;
grant insert, update, delete on public.tn_homepage_sections to authenticated;

create table if not exists public.tn_home_ticker_items (
  id uuid primary key default gen_random_uuid(),
  message text not null check (char_length(btrim(message)) between 2 and 180),
  label text not null default 'TACOMA NIGHTS' check (char_length(label) between 2 and 40),
  link_url text,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  starts_at timestamptz,
  ends_at timestamptz,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at is null or starts_at is null or ends_at > starts_at)
);
create unique index if not exists tn_home_ticker_items_label_message_uidx
on public.tn_home_ticker_items(label,message);
alter table public.tn_home_ticker_items enable row level security;
drop policy if exists "Public can read active ticker items" on public.tn_home_ticker_items;
create policy "Public can read active ticker items" on public.tn_home_ticker_items
for select to anon, authenticated using (
  is_active = true and (starts_at is null or starts_at <= now()) and (ends_at is null or ends_at > now())
);
drop policy if exists "Site admins manage ticker items" on public.tn_home_ticker_items;
create policy "Site admins manage ticker items" on public.tn_home_ticker_items
for all to authenticated using (public.tn_is_site_admin()) with check (public.tn_is_site_admin());
grant select on public.tn_home_ticker_items to anon, authenticated;
grant insert, update, delete on public.tn_home_ticker_items to authenticated;

grant select, update on public.contact_submissions to authenticated;
drop policy if exists "Site admins can read contact submissions" on public.contact_submissions;
create policy "Site admins can read contact submissions" on public.contact_submissions
for select to authenticated using (public.tn_is_site_admin());
drop policy if exists "Site admins can update contact submissions" on public.contact_submissions;
create policy "Site admins can update contact submissions" on public.contact_submissions
for update to authenticated using (public.tn_is_site_admin()) with check (public.tn_is_site_admin());


do $
begin
  if not exists (select 1 from pg_constraint where conname='tn_homepage_sections_safe_image_url') then
    alter table public.tn_homepage_sections add constraint tn_homepage_sections_safe_image_url check (image_url is null or image_url !~* '^\\s*(javascript|data|vbscript):');
  end if;
  if not exists (select 1 from pg_constraint where conname='tn_homepage_sections_safe_link_url') then
    alter table public.tn_homepage_sections add constraint tn_homepage_sections_safe_link_url check (link_url is null or link_url !~* '^\\s*(javascript|data|vbscript):');
  end if;
  if not exists (select 1 from pg_constraint where conname='tn_home_ticker_items_safe_link_url') then
    alter table public.tn_home_ticker_items add constraint tn_home_ticker_items_safe_link_url check (link_url is null or link_url !~* '^\\s*(javascript|data|vbscript):');
  end if;
end $;

insert into public.tn_homepage_sections(section_key,title,eyebrow,description,layout,sort_order,is_enabled)
values
('hero','Your City. Your Stories. Your World.','CrowRules Entertainment presents · The 253','A community television network rooted in Tacoma and the 253.','banner',10,true),
('landmarks','This Is the 253.','Grounded in the place we call home','From Tacoma landmarks to the wider South Sound.','grid',20,true),
('intro','The 253 Is Our Home. The World Is Our Audience.','A community with a voice','Tacoma Nights is built around the people, places, ideas and everyday experiences that make our community unique.','split',25,true),
('shows','Two Shows. One Community.','CrowRules original programming','Tacoma Nights and Back Deck Live.','cards',30,true),
('schedule','Make Room for the Conversation.','Your weekly programming','Find the next Tacoma Nights and Back Deck Live broadcasts.','split',40,true),
('segments','Four Perspectives. Countless Stories.','Four recurring features','The People’s Perspective, Teenager Perspective, Cool Perspective and Weekly Lineup.','grid',50,true),
('region','Made for the World. Focused on the 253.','Local roots · Global reach','Tacoma, Pierce County and the South Sound.','split',60,true),
('community','This Community Isn’t Just Watching.','Your place in the story','Share a story, join a conversation and connect locally.','cards',70,true),
('partners','Let’s Tell the Story Together.','Local roots · Shared impact','Connect with community partners across the 253.','banner',80,true)
on conflict(section_key) do nothing;

insert into public.tn_home_ticker_items(label,message,sort_order,is_active)
values
('TACOMA NIGHTS','TACOMA NIGHTS',10,true),
('BACK DECK LIVE','BACK DECK LIVE',20,true),
('THE PEOPLE’S PERSPECTIVE','THE PEOPLE’S PERSPECTIVE',30,true),
('THE TEENAGER PERSPECTIVE','THE TEENAGER PERSPECTIVE',40,true),
('THE COOL PERSPECTIVE','THE COOL PERSPECTIVE',50,true),
('THE WEEKLY LINEUP','THE WEEKLY LINEUP',60,true),
('LOCAL ROOTS · GLOBAL REACH','LOCAL ROOTS · GLOBAL REACH',70,true)
on conflict (label,message) do nothing;
