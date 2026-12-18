-- Community 28.0: Community Service Marketplace
create table if not exists public.tn_community_service_needs (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid references public.tn_partner_organizations(id) on delete set null,
 submitted_by uuid not null references auth.users(id) on delete cascade,
 title text not null check(length(trim(title)) between 5 and 160),
 category text not null check(category in ('food','housing','environment','youth','education','health','events','supplies','transportation','other')),
 description text not null check(length(trim(description)) between 20 and 5000),
 region text not null, skills text[] not null default '{}', quantity_label text, needed_by date,
 status text not null default 'pending' check(status in ('pending','published','fulfilled','declined','archived')),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index if not exists tn_community_service_needs_public_idx on public.tn_community_service_needs(status,region,category,needed_by);
alter table public.tn_community_service_needs enable row level security;
create policy "public reads published service needs" on public.tn_community_service_needs for select to anon,authenticated using(status in ('published','fulfilled'));
create policy "submitter reads own service needs" on public.tn_community_service_needs for select to authenticated using(submitted_by=(select auth.uid()));
create policy "partner managers read organization needs" on public.tn_community_service_needs for select to authenticated using(organization_id is not null and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_community_service_needs.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager')));
create policy "community members submit service needs" on public.tn_community_service_needs for insert to authenticated with check(submitted_by=(select auth.uid()) and (organization_id is null or exists(select 1 from public.tn_partner_members m where m.organization_id=tn_community_service_needs.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager'))));
create policy "submitter edits pending needs" on public.tn_community_service_needs for update to authenticated using(submitted_by=(select auth.uid()) and status='pending') with check(submitted_by=(select auth.uid()) and status='pending');
create policy "partner managers update organization needs" on public.tn_community_service_needs for update to authenticated using(organization_id is not null and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_community_service_needs.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager'))) with check(organization_id is not null and exists(select 1 from public.tn_partner_members m where m.organization_id=tn_community_service_needs.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager')));
create policy "staff manages service needs" on public.tn_community_service_needs for all to authenticated using(public.tn_is_staff()) with check(public.tn_is_staff());
grant select on public.tn_community_service_needs to anon,authenticated;
grant insert,update on public.tn_community_service_needs to authenticated;
create table if not exists public.tn_community_service_need_responses (
 id uuid primary key default gen_random_uuid(), need_id uuid not null references public.tn_community_service_needs(id) on delete cascade,
 responder_user_id uuid not null references auth.users(id) on delete cascade,
 message text not null check(length(trim(message)) between 10 and 2000),
 status text not null default 'submitted' check(status in ('submitted','accepted','declined','withdrawn')),
 reviewed_by uuid references auth.users(id), reviewed_at timestamptz, created_at timestamptz not null default now(),
 unique(need_id,responder_user_id)
);
create index if not exists tn_community_service_need_responses_need_idx on public.tn_community_service_need_responses(need_id,status);
alter table public.tn_community_service_need_responses enable row level security;
create policy "responders read own need responses" on public.tn_community_service_need_responses for select to authenticated using(responder_user_id=(select auth.uid()));
create policy "need owners read responses" on public.tn_community_service_need_responses for select to authenticated using(exists(select 1 from public.tn_community_service_needs n where n.id=tn_community_service_need_responses.need_id and (n.submitted_by=(select auth.uid()) or (n.organization_id is not null and exists(select 1 from public.tn_partner_members m where m.organization_id=n.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager'))))));
create policy "volunteers respond to published needs" on public.tn_community_service_need_responses for insert to authenticated with check(responder_user_id=(select auth.uid()) and exists(select 1 from public.tn_community_service_needs n where n.id=need_id and n.status='published') and not exists(select 1 from public.tn_community_service_needs n where n.id=need_id and n.submitted_by=(select auth.uid())));
create policy "responders withdraw own responses" on public.tn_community_service_need_responses for update to authenticated using(responder_user_id=(select auth.uid()) and status='submitted') with check(responder_user_id=(select auth.uid()) and status='withdrawn');
create policy "need owners review responses" on public.tn_community_service_need_responses for update to authenticated using(exists(select 1 from public.tn_community_service_needs n where n.id=tn_community_service_need_responses.need_id and (n.submitted_by=(select auth.uid()) or (n.organization_id is not null and exists(select 1 from public.tn_partner_members m where m.organization_id=n.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager')))))) with check(status in ('accepted','declined') and exists(select 1 from public.tn_community_service_needs n where n.id=tn_community_service_need_responses.need_id and (n.submitted_by=(select auth.uid()) or (n.organization_id is not null and exists(select 1 from public.tn_partner_members m where m.organization_id=n.organization_id and m.user_id=(select auth.uid()) and m.status='active' and m.member_role in ('primary_contact','administrator','manager'))))));
create policy "staff manages need responses" on public.tn_community_service_need_responses for all to authenticated using(public.tn_is_staff()) with check(public.tn_is_staff());
grant select,insert,update on public.tn_community_service_need_responses to authenticated;
create or replace function public.tn_guard_service_need_response() returns trigger language plpgsql set search_path=public,pg_temp as $$ begin if new.need_id<>old.need_id or new.responder_user_id<>old.responder_user_id then raise exception 'Response identity cannot be changed'; end if; if new.status is distinct from old.status and new.status in ('accepted','declined') then new.reviewed_by:=auth.uid();new.reviewed_at:=now(); end if;return new;end $$;
revoke all on function public.tn_guard_service_need_response() from public,anon,authenticated;
create trigger tn_guard_service_need_response before update on public.tn_community_service_need_responses for each row execute function public.tn_guard_service_need_response();
