# Tacoma Nights Community Partners

Development foundation for the integrated Tacoma Nights Community Partners initiative.

## Routes
- Public landing page and directory: `/community-partners/`
- Free application: `/community-partners/apply/`
- Public profile: `/community-partners/profile/?slug=<organization-slug>`
- Partner portal: `/community-partners/portal/`
- Staff administration: `/community-partners/admin/`

## Architecture
- Reuses the existing Tacoma Nights Supabase project, browser configuration, Supabase Auth, `tn_memberships`, and `tn_is_staff()`.
- Uses additive tables prefixed `tn_community_partner_` and `tn_community_partners`.
- Public access is limited to approved/published organizations, stories and events.
- Application submissions are public INSERT only; applications are not publicly readable.
- Partner content is scoped to the partner memberships table. Memberships are assigned by staff, never self-selected by browser input.
- Partner media is stored in a private bucket and scoped to the partner UUID folder.
- Story records can link to existing `tn_production_episodes` using `production_episode_id`; `production_status` provides an editorial-to-production handoff state.

## Deployment notes
1. Review and apply `supabase/migrations/20261202090000_tacoma_nights_community_partners.sql` to the existing project.
2. Confirm the Data API exposes the `public` schema; new public tables may require explicit schema exposure in Supabase settings.
3. Ensure the partner contact has a Supabase Auth account before granting portal membership. The current admin workflow creates the organization profile; staff must invite/assign the contact's authenticated user ID in the membership table before portal access.
4. Add CAPTCHA and server-side rate limiting before promoting public applications widely. GitHub Pages and browser code cannot enforce robust per-IP limits.
5. Test RLS using anon, an ordinary authenticated member, an assigned partner user, and an active Tacoma Nights staff account.
6. The branch is not the live GitHub Pages deployment. Merge only after review and testing.

No service-role key is used in browser code.
