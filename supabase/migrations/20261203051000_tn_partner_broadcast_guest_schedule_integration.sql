alter table public.tn_partner_broadcast_requests
 add column if not exists production_guest_id uuid references public.tn_production_guests(id) on delete set null,
 add column if not exists meeting_url text;
alter table public.tn_partner_broadcast_requests drop constraint if exists tn_partner_broadcast_requests_meeting_url_https;
alter table public.tn_partner_broadcast_requests add constraint tn_partner_broadcast_requests_meeting_url_https check (meeting_url is null or meeting_url ~ '^https://');
drop policy if exists tn_partner_broadcast_producer_guest_sync on public.tn_production_guests;
create policy tn_partner_broadcast_producer_guest_sync on public.tn_production_guests for all to authenticated
using (exists(select 1 from public.tn_memberships m where m.user_id=(select auth.uid()) and m.status='active' and m.role in ('administrator','producer','executive_producer')))
with check (exists(select 1 from public.tn_memberships m where m.user_id=(select auth.uid()) and m.status='active' and m.role in ('administrator','producer','executive_producer')));
