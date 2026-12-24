-- Golden Crow Awards season editor privileges
-- Authenticated requests receive SQL privileges for INSERT/UPDATE, while
-- the existing golden_crow_admin_manage_seasons RLS policy limits writes
-- to users for whom public.tn_is_admin() returns true.
grant insert, update on table public.community_golden_crow_seasons to authenticated;
