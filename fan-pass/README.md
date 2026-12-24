# Tacoma Nights Digital Fan Pass

Standalone, unlinked Fan Pass feature. This directory is intentionally not referenced by the homepage, public navigation, segment pages, sitemap, or Mission Control navigation.

## Included
- `index.html`: sign-in, free account creation, personalized front-only Fan Pass, profile name editing, segment affiliations, PNG download, and print/PDF.
- `fan-pass-art.svg`: original Tacoma-inspired metallic card artwork.
- `fan-pass.js`: browser-side Supabase Auth and Fan Pass workflow.
- Database migration: `supabase/migrations/20261223220000_tn_digital_fan_pass.sql`.

## Deployment
1. Apply the SQL migration to the Tacoma Nights Supabase project `tmcdmxolvsawgfnqirmy`.
2. Confirm Supabase Auth email confirmation and redirect URLs permit the standalone Fan Pass page.
3. Open `/fan-pass/` directly for private testing. Do not add a public link until approved.

## Data model
The private `tn_fan_passes` table stores one Fan Pass per authenticated account. Fan IDs are generated server-side. Segment follows reuse the existing `tn_segment_fans` table; this feature does not create duplicate segment affiliation records. Only aggregate fan counts should be exposed publicly.
