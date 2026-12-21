-- Allow listener as a valid community type.
-- The auth.users insert trigger creates a member_profiles row using the
-- column default ('listener'); the previous check constraint rejected it,
-- causing Supabase Auth signup to fail with "Database error saving new user".
alter table public.member_profiles
  drop constraint if exists member_profiles_community_type_check;

alter table public.member_profiles
  add constraint member_profiles_community_type_check
  check (community_type = any (
    array['owner','admin','moderator','member','creator','guest','listener']::text[]
  ));
