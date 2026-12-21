create index if not exists tn_live_site_visitors_page_last_seen_idx
  on public.tn_live_site_visitors(page_path, last_seen_at desc);

create or replace function public.tn_get_live_invite_page_visitors()
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not coalesce(public.tn_is_staff(), false) then
    raise exception 'Production staff access required';
  end if;

  return (
    select count(*)::integer
    from public.tn_live_site_visitors
    where page_path like '%/invite.html'
      and last_seen_at >= now() - interval '5 minutes'
  );
end;
$$;

revoke all on function public.tn_get_live_invite_page_visitors() from public, anon;
grant execute on function public.tn_get_live_invite_page_visitors() to authenticated;
