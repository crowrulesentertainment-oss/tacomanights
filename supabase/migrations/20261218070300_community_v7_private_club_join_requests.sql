drop policy if exists "Members join public clubs" on public.community_club_members;
create policy "Members join or request clubs" on public.community_club_members for insert to authenticated
with check (user_id=auth.uid() and member_role='member' and (
 (membership_status='active' and exists(select 1 from public.community_clubs c where c.id=club_id and c.visibility='public' and c.status='active'))
 or (membership_status='pending' and exists(select 1 from public.community_clubs c where c.id=club_id and c.visibility='private' and c.status='active'))
));
drop policy if exists "Club owners manage join requests" on public.community_club_members;
create policy "Club owners manage join requests" on public.community_club_members for update to authenticated
using (exists(select 1 from public.community_clubs c where c.id=club_id and c.owner_id=auth.uid()))
with check (exists(select 1 from public.community_clubs c where c.id=club_id and c.owner_id=auth.uid()));