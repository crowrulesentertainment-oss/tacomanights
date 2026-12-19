-- Public read access for the Mission Control crew directory.
-- Only approved production roles and explicitly public-safe columns are exposed.
grant select (display_name, role, segment_interests, skills, created_at)
on table public.tn_production_profiles to anon;

drop policy if exists "public directory reads approved production crew"
on public.tn_production_profiles;

create policy "public directory reads approved production crew"
on public.tn_production_profiles
for select
to anon
using (role in ('crew', 'producer', 'admin'));
