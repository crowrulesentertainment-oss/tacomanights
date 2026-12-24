-- Exclude the designated Tacoma Nights owner from public audience analytics.
-- The owner account is already the canonical row in tn_site_admins; the explicit
-- UUID check keeps exclusion effective even if client-side role checks are unavailable.
create or replace function public.tn_track_site_visit(p_visitor_id uuid, p_page_path text default '/')
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_visitor_id is null then raise exception 'Visitor ID is required'; end if;
  if auth.uid() = 'dd6efd8a-b18c-42ea-b28d-8789c9f3b172'::uuid then return; end if;
  insert into public.tn_live_site_visitors(visitor_id,page_path,last_seen_at)
  values(p_visitor_id,left(coalesce(nullif(p_page_path,''),'/'),240),now())
  on conflict(visitor_id) do update
    set page_path=excluded.page_path,last_seen_at=now();
end;
$$;
revoke all on function public.tn_track_site_visit(uuid,text) from public;
grant execute on function public.tn_track_site_visit(uuid,text) to anon,authenticated;

create or replace function public.tn_record_site_page_view(p_visitor_id uuid, p_page_path text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_visitor_id is null then raise exception 'Visitor ID is required'; end if;
  if auth.uid() = 'dd6efd8a-b18c-42ea-b28d-8789c9f3b172'::uuid then return; end if;
  insert into public.tn_site_page_views(visitor_id,page_path,member_id)
  values(p_visitor_id,left(coalesce(nullif(p_page_path,''),'/'),240),auth.uid());
end;
$$;
revoke all on function public.tn_record_site_page_view(uuid,text) from public;
grant execute on function public.tn_record_site_page_view(uuid,text) to anon,authenticated;
