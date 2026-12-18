drop policy if exists "Public attendees and hosts read event programs" on public.community_event_program_items;
create policy "Public attendees hosts and assigned staff read event programs" on public.community_event_program_items for select to authenticated
using (
 exists(select 1 from public.community_events e where e.id=community_event_program_items.event_id
  and ((e.status='published' and e.is_published=true and e.visibility='public' and e.circle_id is null) or e.host_id=(select auth.uid())))
 or exists(select 1 from public.community_event_checkin_staff s where s.event_id=community_event_program_items.event_id and s.user_id=(select auth.uid()))
);