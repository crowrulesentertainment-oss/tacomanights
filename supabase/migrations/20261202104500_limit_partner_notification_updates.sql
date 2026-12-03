-- Partners may acknowledge notifications, but cannot rewrite notification content or ownership.
revoke update on public.tn_community_partner_notifications from authenticated;
grant update (read_at) on public.tn_community_partner_notifications to authenticated;
