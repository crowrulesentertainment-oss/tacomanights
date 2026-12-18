create extension if not exists pgcrypto with schema extensions;

create table if not exists public.community_event_ticket_tokens (
  event_id uuid not null references public.community_events(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  token_hash text not null unique,
  issued_at timestamptz not null default now(),
  used_at timestamptz,
  primary key (event_id, user_id)
);

alter table public.community_event_ticket_tokens enable row level security;
revoke all on table public.community_event_ticket_tokens from public, anon, authenticated;
grant all on table public.community_event_ticket_tokens to service_role;

create or replace function public.issue_community_event_ticket(p_event_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_token text;
begin
  if v_user_id is null then
    raise exception 'authentication_required' using errcode = '28000';
  end if;

  if not exists (
    select 1 from public.community_event_rsvps r
    join public.community_events e on e.id = r.event_id
    where r.event_id = p_event_id
      and r.user_id = v_user_id
      and r.response = 'going'
      and e.is_published = true
      and e.status = 'published'
  ) then
    raise exception 'going_rsvp_required' using errcode = '42501';
  end if;

  v_token := replace(pg_catalog.gen_random_uuid()::text, '-', '')
          || replace(pg_catalog.gen_random_uuid()::text, '-', '');

  insert into public.community_event_ticket_tokens(event_id,user_id,token_hash,issued_at,used_at)
  values (p_event_id,v_user_id,encode(extensions.digest(convert_to(v_token,'UTF8'),'sha256'),'hex'),now(),null)
  on conflict (event_id,user_id) do update
    set token_hash = excluded.token_hash,
        issued_at = excluded.issued_at,
        used_at = null;

  return v_token;
end;
$$;

create or replace function public.scan_community_event_ticket(p_event_id uuid, p_token text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_host uuid := auth.uid();
  v_ticket public.community_event_ticket_tokens%rowtype;
  v_inserted uuid;
begin
  if v_host is null then
    raise exception 'authentication_required' using errcode = '28000';
  end if;

  if not exists (
    select 1 from public.community_events e
    where e.id = p_event_id and e.host_id = v_host
  ) then
    raise exception 'event_host_required' using errcode = '42501';
  end if;

  if p_token is null or length(p_token) <> 64 then
    return jsonb_build_object('status','invalid_ticket');
  end if;

  select * into v_ticket
  from public.community_event_ticket_tokens t
  where t.event_id = p_event_id
    and t.token_hash = encode(extensions.digest(convert_to(p_token,'UTF8'),'sha256'),'hex')
  for update;

  if not found then
    return jsonb_build_object('status','invalid_ticket');
  end if;

  if not exists (
    select 1 from public.community_event_rsvps r
    where r.event_id = p_event_id
      and r.user_id = v_ticket.user_id
      and r.response = 'going'
  ) then
    return jsonb_build_object('status','rsvp_not_eligible');
  end if;

  if v_ticket.used_at is not null or exists (
    select 1 from public.community_event_checkins c
    where c.event_id = p_event_id and c.user_id = v_ticket.user_id
  ) then
    return jsonb_build_object('status','already_checked_in');
  end if;

  update public.community_event_ticket_tokens
  set used_at = now()
  where event_id = p_event_id and user_id = v_ticket.user_id;

  insert into public.community_event_checkins(event_id,user_id,checked_in_by)
  values (p_event_id,v_ticket.user_id,v_host)
  on conflict (event_id,user_id) do nothing
  returning user_id into v_inserted;

  if v_inserted is null then
    return jsonb_build_object('status','already_checked_in');
  end if;

  return jsonb_build_object('status','checked_in','checked_in_at',now());
end;
$$;

revoke all on function public.issue_community_event_ticket(uuid) from public, anon;
revoke all on function public.scan_community_event_ticket(uuid,text) from public, anon;
grant execute on function public.issue_community_event_ticket(uuid) to authenticated;
grant execute on function public.scan_community_event_ticket(uuid,text) to authenticated;
