create table if not exists public.tn_public_navigation_items (
 id uuid primary key default gen_random_uuid(),
 group_name text not null check (char_length(group_name) between 1 and 50),
 label text not null check (char_length(label) between 1 and 80),
 url text not null check (char_length(url) between 1 and 500),
 sort_order integer not null default 100,
 is_enabled boolean not null default true,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint tn_public_navigation_url_safe check (url !~* '^\s*javascript:')
);
alter table public.tn_public_navigation_items enable row level security;
revoke all on public.tn_public_navigation_items from anon, authenticated;
grant select on public.tn_public_navigation_items to anon, authenticated;
grant select,insert,update,delete on public.tn_public_navigation_items to authenticated;
drop policy if exists "Public can read enabled website navigation" on public.tn_public_navigation_items;
create policy "Public can read enabled website navigation" on public.tn_public_navigation_items for select to anon,authenticated using (is_enabled or (select public.tn_is_admin()));
drop policy if exists "Admins manage public website navigation" on public.tn_public_navigation_items;
create policy "Admins manage public website navigation" on public.tn_public_navigation_items for all to authenticated using ((select public.tn_is_admin())) with check ((select public.tn_is_admin()));
insert into public.tn_public_navigation_items(group_name,label,url,sort_order,is_enabled) values
('Watch','Tacoma Nights','home.html#shows',10,true),('Watch','Back Deck Live','shows.html',20,true),('Watch','Episode Archive','episodes.html',30,true),('Watch','Live Center','live.html',40,true),('Watch','Newsroom','newsroom.html',50,true),
('Programming','Weekly Schedule','schedule.html',100,true),('Programming','All Segments','segments.html',110,true),('Programming','People’s Perspective','segments/peoples-perspective.html',120,true),('Programming','Teenager Perspective','segments/teenager-perspective.html',130,true),('Programming','Cool Perspective','segments/cool-perspective.html',140,true),('Programming','Weekly Lineup','segments/weekly-lineup.html',150,true),
('Community','Community Hub','community.html',200,true),('Community','Crew & Admins','crew.html',210,true),('Community','Community Impact','community-impact.html',220,true),('Community','Community Partners','partners.html',230,true),('Community','Local Marketplace','service-marketplace.html',240,true),('Community','Community Resources','governance-resource-exchange.html',250,true),('Community','Joint Projects','governance-joint-projects.html',260,true),('Community','Public Accountability','governance-transparency.html',270,true),('Community','Community Participation','governance-participation.html',280,true),
('Get Involved','Share Your Story','community.html',300,true),('Get Involved','Become a Remote Host','production/remote-host/application.html',310,true),('Get Involved','Volunteer Center','volunteer-center.html',320,true),('Get Involved','Volunteer Training','volunteer-training.html',330,true),('Get Involved','Leadership Pathways','volunteer-pathways.html',340,true),('Get Involved','Volunteer Network','volunteer-network.html',350,true),('Get Involved','Partner Portal','partner-portal.html',360,true),('Get Involved','Partner Invitation','partner-invite.html',370,true),
('About','About Tacoma Nights','about.html',400,true),('About','Contact Us','contact.html',410,true),('About','Email CrowRules','mailto:crowrulesentertainment@gmail.com',420,true)
on conflict do nothing;