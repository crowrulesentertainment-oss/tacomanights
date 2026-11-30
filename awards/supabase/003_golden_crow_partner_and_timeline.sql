-- Extend private partner pipeline and seed public 2027-2029 journey milestones.
alter table public.gc_partners add column if not exists partner_level text not null default 'prospective';
alter table public.gc_partners add column if not exists agreement_status text not null default 'not_discussed';
alter table public.gc_partners add column if not exists benefits text not null default '';
alter table public.gc_partners add column if not exists public_recognition_name text not null default '';
alter table public.gc_partners add column if not exists recognition_permission boolean not null default false;
do $$ begin
 if not exists(select 1 from public.gc_timeline_events where event_year=2027 and title='Foundation & credibility') then insert into public.gc_timeline_events(event_year,title,description,status,public_visible,sort_order) values(2027,'Foundation & credibility','Establish the awards identity, governance, organizing team and community relationships.','planned',true,10); end if;
 if not exists(select 1 from public.gc_timeline_events where event_year=2028 and title='Partnerships & preparation') then insert into public.gc_timeline_events(event_year,title,description,status,public_visible,sort_order) values(2028,'Partnerships & preparation','Build partnerships, finalize program rules and categories, and prepare the inaugural process.','planned',true,20); end if;
 if not exists(select 1 from public.gc_timeline_events where event_year=2029 and title='Planned inaugural awards') then insert into public.gc_timeline_events(event_year,title,description,status,public_visible,sort_order) values(2029,'Planned inaugural awards','Proceed only after formal approval, published rules and operational readiness.','planned',true,30); end if;
end $$;