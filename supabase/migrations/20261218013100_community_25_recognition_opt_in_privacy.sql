-- Enforce volunteer opt-in before publishing recognition identity.
drop policy if exists "Members view published volunteer recognition" on public.community_volunteer_recognition;
create policy "Members view opted-in volunteer recognition" on public.community_volunteer_recognition for select to authenticated
using (
 (user_id = (select auth.uid()))
 or (select public.crowrules_is_admin())
 or (
   is_published
   and exists (
     select 1 from public.community_volunteer_profiles vp
     where vp.user_id = community_volunteer_recognition.user_id
       and vp.public_recognition_opt_in = true
   )
 )
);
