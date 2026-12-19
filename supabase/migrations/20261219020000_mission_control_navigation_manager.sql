-- Mission Control shared navigation menu configuration.
-- Staff can read the active menu; only Main Administrators can change it.
create table if not exists public.tn_mc_navigation_items (
  page_key text primary key check (page_key ~ '^[a-z][a-z0-9_]{1,39}$'),
  label text not null check (char_length(label) between 1 and 80),
  group_name text not null check (group_name in ('COMMAND CENTER','PROGRAMMING','PEOPLE & COMMUNITY','PUBLIC WEBSITE','PRODUCTION SYSTEM')),
  icon text not null default '•' check (char_length(icon) <= 8),
  sort_order integer not null default 100 check (sort_order between 1 and 9999),
  is_enabled boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.tn_mc_navigation_items enable row level security;
revoke all on table public.tn_mc_navigation_items from anon, authenticated;
grant select, insert, update, delete on table public.tn_mc_navigation_items to authenticated;
drop policy if exists "Production staff can read Mission Control navigation" on public.tn_mc_navigation_items;
create policy "Production staff can read Mission Control navigation"
on public.tn_mc_navigation_items for select to authenticated
using ((select public.tn_is_staff()));
drop policy if exists "Main administrators manage Mission Control navigation" on public.tn_mc_navigation_items;
create policy "Main administrators manage Mission Control navigation"
on public.tn_mc_navigation_items for all to authenticated
using ((select public.tn_is_admin()))
with check ((select public.tn_is_admin()));
insert into public.tn_mc_navigation_items (page_key,label,group_name,icon,sort_order,is_enabled) values
('overview','Overview','COMMAND CENTER','⌂',10,true),
('shows','Show Management','PROGRAMMING','▣',100,true),
('segments','Segment Studio','PROGRAMMING','◈',110,true),
('episodes','Episode Studio','PROGRAMMING','▶',120,true),
('calendar','Programming Calendar','PROGRAMMING','▦',130,true),
('contributors','Contributors & Remote Hosts','PEOPLE & COMMUNITY','♙',200,true),
('submissions','Community Submissions','PEOPLE & COMMUNITY','✉',210,true),
('community','Community Moderation','PEOPLE & COMMUNITY','◉',220,true),
('partners','Community Partners','PEOPLE & COMMUNITY','◇',230,true),
('sections','Website Sections','PUBLIC WEBSITE','▦',300,true),
('newsroom','Newsroom Manager','PUBLIC WEBSITE','▤',310,true),
('ticker','Home Ticker Manager','PUBLIC WEBSITE','▰',320,true),
('contact','Contact Inbox','PUBLIC WEBSITE','✉',330,true),
('approvals','Editorial & Approvals','PUBLIC WEBSITE','✓',340,true),
('tools','Existing Production Tools','PRODUCTION SYSTEM','⚙',400,true),
('settings','Settings & Access','PRODUCTION SYSTEM','☷',410,true)
on conflict (page_key) do nothing;