create table if not exists public.community_volunteer_shifts (
 id uuid primary key default gen_random_uuid(),
 opportunity_id uuid not null references public.community_opportunities(id) on delete cascade,
 title text not null check (char_length(btrim(title)) between 4 and 160),
 description text not null default '' check (char_length(description)<=2000),
 starts_at timestamptz not null,
 ends_at timestamptz not null,
 location text not null default '',
 capacity integer check (capacity is null or capacity between 1 and 10000),
 instructions text not null default '' check (char_length(instructions)<=2000),
 is_published boolean not null default false,
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint community_volunteer_shift_time_check check (ends_at>starts_at and ends_at-starts_at<=interval '24 hours'),
 constraint community_volunteer_shift_quarter_hour_check check (extract(epoch from (ends_at-starts_at))::bigint % 900 = 0)
);
create index if not exists community_volunteer_shifts_opportunity_idx on public.community_volunteer_shifts(opportunity_id,starts_at);
create index if not exists community_volunteer_shifts_public_idx on public.community_volunteer_shifts(is_published,starts_at);
create table if not exists public.community_volunteer_shift_signups (
 id uuid primary key default gen_random_uuid(),
 shift_id uuid not null references public.community_volunteer_shifts(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 status text not null default 'confirmed' check (status in ('confirmed','waitlisted','withdrawn')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique(shift_id,user_id)
);
create index if not exists community_volunteer_shift_signups_user_idx on public.community_volunteer_shift_signups(user_id,status);
create table if not exists public.community_volunteer_shift_attendance (
 id uuid primary key default gen_random_uuid(),
 signup_id uuid not null unique references public.community_volunteer_shift_signups(id) on delete cascade,
 status text not null check (status in ('attended','no_show')),
 marked_by uuid not null references auth.users(id),
 marked_at timestamptz not null default now(),
 impact_entry_id uuid references public.community_impact_entries(id) on delete set null
);
alter table public.community_volunteer_shifts enable row level security;
alter table public.community_volunteer_shift_signups enable row level security;
alter table public.community_volunteer_shift_attendance enable row level security;
revoke all on public.community_volunteer_shifts,public.community_volunteer_shift_signups,public.community_volunteer_shift_attendance from public,anon;
grant select,insert,update,delete on public.community_volunteer_shifts to authenticated;
grant select on public.community_volunteer_shift_signups,public.community_volunteer_shift_attendance to authenticated;
drop policy if exists "Members view published volunteer shifts" on public.community_volunteer_shifts;
create policy "Members view published volunteer shifts" on public.community_volunteer_shifts for select to authenticated using (is_published or (select public.crowrules_is_admin()));
drop policy if exists "Admins manage volunteer shifts" on public.community_volunteer_shifts;
create policy "Admins manage volunteer shifts" on public.community_volunteer_shifts for all to authenticated using ((select public.crowrules_is_admin())) with check ((select public.crowrules_is_admin()) and created_by=(select auth.uid()));
drop policy if exists "Members view own volunteer shift signups" on public.community_volunteer_shift_signups;
create policy "Members view own volunteer shift signups" on public.community_volunteer_shift_signups for select to authenticated using (user_id=(select auth.uid()) or (select public.crowrules_is_admin()));
drop policy if exists "Members view own shift attendance" on public.community_volunteer_shift_attendance;
create policy "Members view own shift attendance" on public.community_volunteer_shift_attendance for select to authenticated using (exists(select 1 from public.community_volunteer_shift_signups s where s.id=signup_id and s.user_id=(select auth.uid())) or (select public.crowrules_is_admin()));
create or replace function public.community_volunteer_join_shift(p_shift_id uuid)
returns table(signup_id uuid, signup_status text) language plpgsql security definer set search_path=''
as $$
declare v_shift public.community_volunteer_shifts%rowtype; v_count integer; v_id uuid; v_status text;
begin
 if auth.uid() is null then raise exception 'Sign in to join a volunteer shift'; end if;
 select * into v_shift from public.community_volunteer_shifts where id=p_shift_id and is_published for update;
 if not found then raise exception 'Volunteer shift is not available'; end if;
 if v_shift.starts_at<=now() then raise exception 'This shift has already started'; end if;
 if exists(select 1 from public.community_volunteer_shift_signups where shift_id=p_shift_id and user_id=auth.uid() and status<>'withdrawn') then raise exception 'You already have an active signup for this shift'; end if;
 select count(*) into v_count from public.community_volunteer_shift_signups where shift_id=p_shift_id and status='confirmed';
 v_status:=case when v_shift.capacity is null or v_count<v_shift.capacity then 'confirmed' else 'waitlisted' end;
 insert into public.community_volunteer_shift_signups(shift_id,user_id,status) values(p_shift_id,auth.uid(),v_status)
 on conflict(shift_id,user_id) do update set status=excluded.status,updated_at=now()
 returning id,status into v_id,v_status;
 return query select v_id,v_status;
end; $$;
create or replace function public.community_volunteer_withdraw_shift(p_signup_id uuid)
returns void language plpgsql security definer set search_path=''
as $$
declare v_shift uuid;
begin
 select shift_id into v_shift from public.community_volunteer_shift_signups where id=p_signup_id and user_id=auth.uid() and status in ('confirmed','waitlisted');
 if v_shift is null then raise exception 'Active signup not found'; end if;
 perform 1 from public.community_volunteer_shifts where id=v_shift for update;
 update public.community_volunteer_shift_signups set status='withdrawn',updated_at=now() where id=p_signup_id and user_id=auth.uid() and status in ('confirmed','waitlisted');
 with next_person as (select id from public.community_volunteer_shift_signups where shift_id=v_shift and status='waitlisted' order by created_at,id limit 1)
 update public.community_volunteer_shift_signups set status='confirmed',updated_at=now() where id in(select id from next_person);
end; $$;
create or replace function public.community_volunteer_mark_attendance(p_signup_id uuid,p_attended boolean)
returns uuid language plpgsql security definer set search_path=''
as $$
declare v_signup public.community_volunteer_shift_signups%rowtype; v_shift public.community_volunteer_shifts%rowtype; v_attendance uuid; v_impact uuid; v_hours numeric;
begin
 if not public.crowrules_is_admin() then raise exception 'Administrator access required'; end if;
 select * into v_signup from public.community_volunteer_shift_signups where id=p_signup_id for update;
 if not found or v_signup.status<>'confirmed' then raise exception 'Confirmed volunteer signup not found'; end if;
 select * into v_shift from public.community_volunteer_shifts where id=v_signup.shift_id;
 if exists(select 1 from public.community_volunteer_shift_attendance where signup_id=p_signup_id) then raise exception 'Attendance has already been recorded'; end if;
 insert into public.community_volunteer_shift_attendance(signup_id,status,marked_by) values(p_signup_id,case when p_attended then 'attended' else 'no_show' end,auth.uid()) returning id into v_attendance;
 if p_attended then
  v_hours:=extract(epoch from (v_shift.ends_at-v_shift.starts_at))/3600;
  insert into public.community_impact_entries(user_id,title,description,hours,service_date,status,review_note,reviewed_by,reviewed_at)
  values(v_signup.user_id,'Volunteer shift: '||v_shift.title,coalesce(v_shift.description,'')||case when v_shift.location<>'' then ' Location: '||v_shift.location else '' end,v_hours,(v_shift.starts_at at time zone 'America/Los_Angeles')::date,'approved','Verified through volunteer shift attendance.',auth.uid(),now())
  returning id into v_impact;
  update public.community_volunteer_shift_attendance set impact_entry_id=v_impact where id=v_attendance;
 end if;
 return v_attendance;
end; $$;
revoke all on function public.community_volunteer_join_shift(uuid) from public,anon;
revoke all on function public.community_volunteer_withdraw_shift(uuid) from public,anon;
revoke all on function public.community_volunteer_mark_attendance(uuid,boolean) from public,anon;
grant execute on function public.community_volunteer_join_shift(uuid) to authenticated;
grant execute on function public.community_volunteer_withdraw_shift(uuid) to authenticated;
grant execute on function public.community_volunteer_mark_attendance(uuid,boolean) to authenticated;