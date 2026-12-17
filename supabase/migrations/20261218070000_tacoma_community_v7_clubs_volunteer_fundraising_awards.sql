-- Tacoma Nights Community 7.0
create table if not exists public.community_clubs (
 id uuid primary key default gen_random_uuid(),
 name text not null check (char_length(name) between 3 and 70),
 slug text not null unique,
 description text not null default '' check (char_length(description) <= 1200),
 topic text not null default 'General',
 visibility text not null default 'public' check (visibility in ('public','private')),
 owner_id uuid not null references auth.users(id) on delete cascade,
 status text not null default 'active' check (status in ('active','archived')),
 created_at timestamptz not null default now()
);
create table if not exists public.community_club_members (
 club_id uuid not null references public.community_clubs(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 member_role text not null default 'member' check (member_role in ('owner','moderator','member')),
 membership_status text not null default 'active' check (membership_status in ('active','pending')),
 joined_at timestamptz not null default now(),
 primary key(club_id,user_id)
);
create table if not exists public.community_volunteer_signups (
 id uuid primary key default gen_random_uuid(),
 opportunity_id uuid not null references public.community_opportunities(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 note text not null default '' check (char_length(note)<=1000),
 status text not null default 'interested' check (status in ('interested','confirmed','completed','withdrawn')),
 created_at timestamptz not null default now(),
 unique(opportunity_id,user_id)
);
create table if not exists public.community_fundraising_campaigns (
 id uuid primary key default gen_random_uuid(),
 title text not null check (char_length(title) between 5 and 140),
 description text not null check (char_length(description) between 10 and 3000),
 beneficiary text not null,
 goal_amount numeric(12,2) not null check (goal_amount>0),
 pledged_amount numeric(12,2) not null default 0 check (pledged_amount>=0),
 currency text not null default 'USD' check (currency='USD'),
 external_donation_url text,
 starts_at timestamptz not null default now(),
 ends_at timestamptz,
 status text not null default 'pending' check (status in ('pending','published','closed','rejected')),
 created_by uuid not null references auth.users(id) on delete cascade,
 created_at timestamptz not null default now(),
 check (ends_at is null or ends_at>starts_at),
 check (external_donation_url is null or external_donation_url ~ '^https?://')
);
create table if not exists public.community_fundraising_pledges (
 id uuid primary key default gen_random_uuid(),
 campaign_id uuid not null references public.community_fundraising_campaigns(id) on delete cascade,
 user_id uuid references auth.users(id) on delete set null,
 amount numeric(12,2) not null check (amount>0),
 message text not null default '' check (char_length(message)<=500),
 is_public boolean not null default false,
 created_at timestamptz not null default now()
);
create table if not exists public.community_golden_crow_nominations (
 id uuid primary key default gen_random_uuid(),
 award_year integer not null check (award_year between 2026 and 2100),
 award_category text not null check (award_category in ('community_leader','conversation_starter','helpful_neighbor','local_impact','rising_voice')),
 nominee_user_id uuid not null references auth.users(id) on delete cascade,
 nominator_user_id uuid not null references auth.users(id) on delete cascade,
 statement text not null check (char_length(statement) between 30 and 1200),
 status text not null default 'pending' check (status in ('pending','approved','rejected')),
 created_at timestamptz not null default now(),
 unique(award_year,award_category,nominee_user_id,nominator_user_id)
);
create table if not exists public.community_golden_crow_votes (
 id uuid primary key default gen_random_uuid(),
 nomination_id uuid not null references public.community_golden_crow_nominations(id) on delete cascade,
 voter_user_id uuid not null references auth.users(id) on delete cascade,
 created_at timestamptz not null default now(),
 unique(nomination_id,voter_user_id)
);
create index if not exists community_clubs_status_idx on public.community_clubs(status,visibility);
create index if not exists community_volunteer_signups_opportunity_idx on public.community_volunteer_signups(opportunity_id,status);
create index if not exists community_fundraising_status_idx on public.community_fundraising_campaigns(status,starts_at);
create index if not exists community_golden_nominations_cycle_idx on public.community_golden_crow_nominations(award_year,award_category,status);
create or replace function public.community_v7_club_owner_member() returns trigger language plpgsql security definer set search_path=public as $$
begin insert into public.community_club_members(club_id,user_id,member_role) values(new.id,new.owner_id,'owner') on conflict do nothing; return new; end $$;
drop trigger if exists community_v7_club_owner_member on public.community_clubs;
create trigger community_v7_club_owner_member after insert on public.community_clubs for each row execute function public.community_v7_club_owner_member();
create or replace function public.community_v7_pledge_total() returns trigger language plpgsql security definer set search_path=public as $$
begin
 if tg_op='INSERT' then update public.community_fundraising_campaigns set pledged_amount=pledged_amount+new.amount where id=new.campaign_id;
 elsif tg_op='DELETE' then update public.community_fundraising_campaigns set pledged_amount=greatest(0,pledged_amount-old.amount) where id=old.campaign_id;
 end if;
 return coalesce(new,old);
end $$;
drop trigger if exists community_v7_pledge_total on public.community_fundraising_pledges;
create trigger community_v7_pledge_total after insert or delete on public.community_fundraising_pledges for each row execute function public.community_v7_pledge_total();
alter table public.community_clubs enable row level security;
alter table public.community_club_members enable row level security;
alter table public.community_volunteer_signups enable row level security;
alter table public.community_fundraising_campaigns enable row level security;
alter table public.community_fundraising_pledges enable row level security;
alter table public.community_golden_crow_nominations enable row level security;
alter table public.community_golden_crow_votes enable row level security;
create policy "Public clubs visible" on public.community_clubs for select to anon,authenticated using (status='active' and visibility='public');
create policy "Club owners read own clubs" on public.community_clubs for select to authenticated using (owner_id=auth.uid());
create policy "Members create clubs" on public.community_clubs for insert to authenticated with check (owner_id=auth.uid());
create policy "Owners manage clubs" on public.community_clubs for update to authenticated using (owner_id=auth.uid()) with check (owner_id=auth.uid());
create policy "Members read own memberships" on public.community_club_members for select to authenticated using (user_id=auth.uid() or exists(select 1 from public.community_clubs c where c.id=club_id and c.owner_id=auth.uid()));
create policy "Members join public clubs" on public.community_club_members for insert to authenticated with check (user_id=auth.uid() and member_role='member' and membership_status='active' and exists(select 1 from public.community_clubs c where c.id=club_id and c.visibility='public' and c.status='active'));
create policy "Members leave clubs" on public.community_club_members for delete to authenticated using (user_id=auth.uid() and member_role<>'owner');
create policy "Volunteer signups own rows" on public.community_volunteer_signups for select to authenticated using (user_id=auth.uid());
create policy "Members sign up for published opportunities" on public.community_volunteer_signups for insert to authenticated with check (user_id=auth.uid() and exists(select 1 from public.community_opportunities o where o.id=opportunity_id and o.status='published' and o.opportunity_type='volunteer'));
create policy "Members withdraw own signup" on public.community_volunteer_signups for update to authenticated using (user_id=auth.uid()) with check (user_id=auth.uid() and status='withdrawn');
create policy "Published campaigns visible" on public.community_fundraising_campaigns for select to anon,authenticated using (status='published');
create policy "Campaign creators read own submissions" on public.community_fundraising_campaigns for select to authenticated using (created_by=auth.uid());
create policy "Members submit campaigns for review" on public.community_fundraising_campaigns for insert to authenticated with check (created_by=auth.uid() and status='pending' and pledged_amount=0);
create policy "Admins manage campaigns" on public.community_fundraising_campaigns for all to authenticated using ((select private.crowrules_is_admin_impl())) with check ((select private.crowrules_is_admin_impl()));
create policy "Pledges insert on published campaigns" on public.community_fundraising_pledges for insert to authenticated with check (user_id=auth.uid() and exists(select 1 from public.community_fundraising_campaigns c where c.id=campaign_id and c.status='published'));
create policy "Users read own pledges" on public.community_fundraising_pledges for select to authenticated using (user_id=auth.uid());
create policy "Admins read all pledges" on public.community_fundraising_pledges for select to authenticated using ((select private.crowrules_is_admin_impl()));
create policy "Public approved nominations visible" on public.community_golden_crow_nominations for select to anon,authenticated using (status='approved');
create policy "Nominators read own nominations" on public.community_golden_crow_nominations for select to authenticated using (nominator_user_id=auth.uid());
create policy "Members nominate community members" on public.community_golden_crow_nominations for insert to authenticated with check (nominator_user_id=auth.uid() and nominee_user_id<>auth.uid() and status='pending');
create policy "Admins review nominations" on public.community_golden_crow_nominations for update to authenticated using ((select private.crowrules_is_admin_impl())) with check ((select private.crowrules_is_admin_impl()));
create policy "Approved nomination votes visible in aggregate only" on public.community_golden_crow_votes for select to authenticated using (voter_user_id=auth.uid() or (select private.crowrules_is_admin_impl()));
create policy "One vote per member per nominee" on public.community_golden_crow_votes for insert to authenticated with check (voter_user_id=auth.uid() and exists(select 1 from public.community_golden_crow_nominations n where n.id=nomination_id and n.status='approved'));
