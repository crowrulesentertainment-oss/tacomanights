-- The membership helper only checks the caller's own membership row.
-- Keep it invoker-security so the table's RLS remains in force.
create or replace function public.tn_is_community_partner_member(p_partner_id uuid)
returns boolean
language sql stable security invoker
set search_path = public
as $$
  select auth.uid() is not null and exists (
    select 1 from public.tn_community_partner_members m
    where m.partner_id = p_partner_id and m.user_id = auth.uid()
  );
$$;
revoke all on function public.tn_is_community_partner_member(uuid) from public, anon;
grant execute on function public.tn_is_community_partner_member(uuid) to authenticated;
