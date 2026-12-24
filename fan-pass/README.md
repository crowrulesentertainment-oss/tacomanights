# Tacoma Nights Digital Fan Pass

Standalone, unlinked Fan Pass feature. It is intentionally not referenced by the homepage, public navigation, segment pages, sitemap, or Mission Control navigation.

## Included
- `index.html`: sign-in, free account creation, personalized front-only Fan Pass, profile name editing, segment affiliations, PNG download, and print/PDF.
- `fan-pass-art.svg`: original Tacoma-inspired metallic card artwork.
- `fan-pass.js`: browser-side Supabase Auth and Fan Pass workflow.
- Database migration: `supabase/migrations/20261223220000_tn_digital_fan_pass.sql`.

## Database
The migration has been applied to the Tacoma Nights Supabase project `tmcdmxolvsawgfnqirmy`.
The `tn_fan_passes` table is protected by owner-only RLS. The browser can insert only a display name; the database assigns the account ID, unique fan number, Fan ID, and membership timestamp. Members can only read or update their own display name. Segment follows reuse the existing `tn_segment_fans` table.

## Testing
Open `/fan-pass/` directly for testing. Sign-in is required to view a pass. Supabase Auth email confirmation and redirect URL settings must allow the standalone Fan Pass URL. The page is marked `noindex,nofollow`.

Do not add a public link until approved.
