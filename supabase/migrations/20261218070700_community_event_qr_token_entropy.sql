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

  v_token := encode(extensions.gen_random_bytes(32),'hex');

  insert into public.community_event_ticket_tokens(event_id,user_id,token_hash,issued_at,used_at)
  values (p_event_id,v_user_id,encode(extensions.digest(convert_to(v_token,'UTF8'),'sha256'),'hex'),now(),null)
  on conflict (event_id,user_id) do update
    set token_hash = excluded.token_hash,
        issued_at = excluded.issued_at,
        used_at = null;

  return v_token;
end;
$$;

revoke all on function public.issue_community_event_ticket(uuid) from public, anon;
grant execute on function public.issue_community_event_ticket(uuid) to authenticated;