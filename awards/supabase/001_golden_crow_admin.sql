-- Golden Crow Awards Administration Center
-- Run in the Supabase SQL Editor for project cevylpnoexugwgygvtgu.
-- Uses existing public.tn_memberships roles; no service-role key is used in the browser.

create schema if not exists gc_private;
revoke all on schema gc_private from public;
grant usage on schema gc_private to authenticated;

create or replace function gc_private.gc_can_view_admin()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.tn_memberships m
    where m.user_id = (select auth.uid())
      and m.status = 'active'
      and m.role in ('administrator','producer','editor','moderator')
  );
$$;

create or replace function gc_private.gc_can_edit_admin()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.tn_memberships m
    where m.user_id = (select auth.uid())
      and m.status = 'active'
      and m.role in ('administrator','producer','editor')
  );
$$;

create or replace function gc_private.gc_can_delete_admin()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.tn_memberships m
    where m.user_id = (select auth.uid())
      and m.status = 'active'
      and m.role in ('administrator','producer')
  );
$$;

revoke all on function gc_private.gc_can_view_admin() from public;
revoke all on function gc_private.gc_can_edit_admin() from public;
revoke all on function gc_private.gc_can_delete_admin() from public;
grant execute on function gc_private.gc_can_view_admin() to authenticated;
grant execute on function gc_private.gc_can_edit_admin() to authenticated;
grant execute on function gc_private.gc_can_delete_admin() to authenticated;

create table if not exists public.gc_award_years (
  id uuid primary key default gen_random_uuid(),
  year integer not null unique check (year between 2027 and 2100),
  program_name text not null default 'Golden Crow Awards',
  stage text not null default 'foundation' check (stage in ('foundation','partnership','launch','completed','paused')),
  public_status text not null default 'development' check (public_status in ('development','announced','open','closed','completed')),
  target_date date,
  notes text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.gc_milestones (
  id uuid primary key default gen_random_uuid(),
  year integer not null references public.gc_award_years(year) on delete cascade,
  title text not null,
  description text not null default '',
  status text not null default 'not_started' check (status in ('not_started','in_progress','blocked','complete')),
  due_date date,
  sort_order integer not null default 100,
  owner text not null default '',
  archived boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.gc_categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  group_name text not null default 'Community',
  description text not null default '',
  status text not null default 'proposed' check (status in ('proposed','approved','archived')),
  selection_method text not null default 'committee' check (selection_method in ('committee','public_vote','hybrid','to_be_determined')),
  year integer not null default 2029,
  sort_order integer not null default 100,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (year, name)
);

create table if not exists public.gc_partners (
  id uuid primary key default gen_random_uuid(),
  organization_name text not null,
  contact_name text not null default '',
  email text not null default '',
  phone text not null default '',
  partner_type text not null default 'community' check (partner_type in ('community','business','media','in_kind','presenting','category')),
  status text not null default 'prospect' check (status in ('prospect','contacted','meeting','interested','committed','declined','inactive')),
  contribution text not null default '',
  next_step text not null default '',
  follow_up_date date,
  notes text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.gc_committee (
  id uuid primary key default gen_random_uuid(),
  display_name text not null,
  role_title text not null default 'Founding committee',
  email text not null default '',
  organization text not null default '',
  status text not null default 'prospect' check (status in ('prospect','invited','confirmed','inactive')),
  expertise text not null default '',
  conflict_notes text not null default '',
  notes text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.gc_activity (
  id bigint generated always as identity primary key,
  actor_id uuid references auth.users(id) on delete set null,
  actor_email text not null default '',
  action text not null,
  record_type text not null,
  record_label text not null default '',
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

do $$
declare t text;
begin
  foreach t in array array['gc_award_years','gc_milestones','gc_categories','gc_partners','gc_committee','gc_activity']
  loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists %I on public.%I', t || '_view', t);
    execute format('drop policy if exists %I on public.%I', t || '_insert', t);
    execute format('drop policy if exists %I on public.%I', t || '_update', t);
    execute format('drop policy if exists %I on public.%I', t || '_delete', t);
    execute format('create policy %I on public.%I for select to authenticated using (gc_private.gc_can_view_admin())', t || '_view', t);
    execute format('create policy %I on public.%I for insert to authenticated with check (gc_private.gc_can_edit_admin())', t || '_insert', t);
    execute format('create policy %I on public.%I for update to authenticated using (gc_private.gc_can_edit_admin()) with check (gc_private.gc_can_edit_admin())', t || '_update', t);
    execute format('create policy %I on public.%I for delete to authenticated using (gc_private.gc_can_delete_admin())', t || '_delete', t);
  end loop;
end $$;

grant select, insert, update, delete on public.gc_award_years, public.gc_milestones, public.gc_categories, public.gc_partners, public.gc_committee to authenticated;
grant select, insert on public.gc_activity to authenticated;
grant usage, select on sequence public.gc_activity_id_seq to authenticated;

insert into public.gc_award_years (year,stage,public_status,notes)
values
 (2027,'foundation','development','Establish identity, credibility, governance, website and community relationships. No competitive awards this year.'),
 (2028,'partnership','development','Recruit partners, finalize categories and rules, test systems and prepare the inaugural program.'),
 (2029,'launch','announced','Planned inaugural awards year. Nominations and voting remain closed until formally approved and announced.')
on conflict (year) do nothing;

insert into public.gc_milestones (year,title,description,status,sort_order)
values
 (2027,'Publish mission and program principles','Establish purpose, geographic scope, independence and transparency commitments.','in_progress',10),
 (2027,'Recruit founding organizing team','Identify people with community, event, media, governance and operations experience.','not_started',20),
 (2027,'Build community credibility','Publish community spotlights and begin listening to local organizations.','not_started',30),
 (2027,'Begin partner outreach','Start relationship-building with local businesses, nonprofits and media.','not_started',40),
 (2028,'Finalize categories and eligibility','Approve balanced categories and publish eligibility standards.','not_started',10),
 (2028,'Confirm judging and voting rules','Document conflicts, recusal, verification, privacy and tie-breaking.','not_started',20),
 (2028,'Recruit partners and sponsors','Develop written agreements and clear sponsor-independence boundaries.','not_started',30),
 (2028,'Test nomination and voting systems','Complete security, accessibility, privacy and operational testing.','not_started',40),
 (2028,'Finalize trophy and ceremony plan','Commission trophy and confirm realistic venue, production and budget.','not_started',50),
 (2029,'Open inaugural nominations','Only after formal approval, published rules and operational readiness.','not_started',10),
 (2029,'Verify nominees and announce finalists','Review eligibility, permissions and finalist selection records.','not_started',20),
 (2029,'Conduct voting and present awards','Verify results and produce the inaugural awards ceremony.','not_started',30)
on conflict do nothing;

insert into public.gc_categories (name,group_name,description,status,selection_method,year,sort_order)
values
 ('Person of the Year','Community','A person whose work, leadership or service made a meaningful difference.','proposed','to_be_determined',2029,10),
 ('Community Leader of the Year','Community','Leadership that brings people together and helps the region move forward.','proposed','to_be_determined',2029,20),
 ('Volunteer of the Year','Service','Exceptional generosity of time, energy and service.','proposed','to_be_determined',2029,30),
 ('Unsung Hero Award','Service','A person whose quiet contributions have made a lasting impact.','proposed','to_be_determined',2029,40),
 ('Business of the Year','Business','A local business recognized for service, quality and community contribution.','proposed','to_be_determined',2029,50),
 ('Small Business of the Year','Business','A small business with a positive local presence and impact.','proposed','to_be_determined',2029,60),
 ('Local Artist of the Year','Arts','Creative achievement and contribution to the local arts community.','proposed','to_be_determined',2029,70),
 ('Content Creator of the Year','Media','Distinctive, responsible and meaningful local storytelling.','proposed','to_be_determined',2029,80),
 ('Local Podcast of the Year','Media','A podcast that informs, entertains or connects the community.','proposed','to_be_determined',2029,90),
 ('Community Event of the Year','Culture','An event that creates connection, celebration or lasting memories.','proposed','to_be_determined',2029,100),
 ('Educator of the Year','Education','Dedication to learning, mentorship and student success.','proposed','to_be_determined',2029,110),
 ('Athlete of the Year','Sports','Outstanding athletic achievement and sportsmanship.','proposed','to_be_determined',2029,120),
 ('Community Impact Award','Impact','A project or organization creating measurable positive change.','proposed','to_be_determined',2029,130),
 ('Lifetime Achievement Award','Legacy','A lasting record of service, leadership or creative contribution.','proposed','to_be_determined',2029,140),
 ('People''s Choice Award','Audience','A public-voted recognition from eligible finalists.','proposed','public_vote',2029,150)
on conflict (year,name) do nothing;
