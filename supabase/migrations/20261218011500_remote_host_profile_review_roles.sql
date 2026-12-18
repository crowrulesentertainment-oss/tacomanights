alter table public.tn_production_profiles drop constraint if exists tn_production_profiles_role_check;
alter table public.tn_production_profiles add constraint tn_production_profiles_role_check
check (role in ('pending','crew','producer','admin','suspended'));
