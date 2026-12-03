# Phase 2.1 — Television Programming & Editorial Automation

## What this phase adds

Phase 2.1 connects the existing Tacoma Nights Content Studio and Production Headquarters. It intentionally reuses the existing production calendar, episode planner, private contributor upload workflow, and editorial content library rather than introducing a second scheduling system.

### Unified programming calendar

- Production Headquarters remains the source of truth for production events and episode schedules.
- Calendar events can now be associated with a production episode.
- Editorial items with a scheduled publication timestamp appear in the same calendar view.
- Calendar and premiere timestamps are interpreted in the `America/Los_Angeles` timezone.
- The event-type selector now uses values allowed by the existing `tn_production_calendar_event_type_check` constraint.
- Episode creation now uses the existing database-supported episode status values.

### Episode-to-segment relationships

The existing `tn_content.metadata` JSONB column stores the relationship:

```json
{
  "production_episode_id": "PRODUCTION_EPISODE_UUID",
  "production_episode_label": "S02E01 · Episode title"
}
```

- Content Studio provides an episode picker backed by `tn_production_episodes`.
- The Production Headquarters episode planner shows linked articles, perspectives, original segments and spotlights.
- Public segment cards show the linked episode label when the content is published.
- No join table or new content-type value is required.

### Scheduled publishing

Content remains in the existing `draft` status while it waits for its scheduled publish time. The schedule is stored in `tn_content.metadata.scheduled_publish_at` as an ISO 8601 timestamp.

- Content Studio interprets the entered date/time as Tacoma / Pacific time.
- A private database function `private.tn_publish_due_content()` checks due drafts.
- Supabase Cron runs the function every minute using job `tn-publish-scheduled-content`.
- When a scheduled time arrives, the worker changes the item to `published` and sets `published_at`.
- The function is not executable by public, anon, authenticated, or service_role clients; it is owned/executed by the database cron role.
- Manual publishing clears the scheduled timestamp so an item cannot be unintentionally re-queued.

### Episode artwork

A dedicated public-read Storage bucket, `tacoma-nights-artwork`, stores editorial artwork.

- Maximum upload size: 10 MB.
- Accepted types: JPEG, PNG, WebP and AVIF.
- Public read is enabled so published pages can display artwork.
- Upload, update and delete are restricted to authenticated users for whom the existing `public.tn_is_staff()` check returns true.
- Artwork URLs and alt text are saved to the existing `tn_content.image_url` and `metadata.artwork_alt` fields.
- The existing private production-media bucket remains private and unchanged.

### Producer dashboard

The existing Production Headquarters overview now includes editorial counts for:

- Scheduled publishing
- Published / live content
- In-review content
- Ready-to-publish drafts

The Episodes & Planning page shows linked editorial items for each episode. The Production Calendar includes scheduled editorial content alongside recording sessions, deadlines, premieres and other production events. A shortcut links producers directly to the Content Studio.

## Database changes

The hosted Supabase project was updated using the SQL in [phase-2-1-editorial-automation.sql](../database/phase-2-1-editorial-automation.sql).

- Created the `tacoma-nights-artwork` Storage bucket and its access policies.
- Added staff read policies for the existing production episode and calendar tables, allowing approved Content Studio staff to select episodes.
- Added a production-team read policy for `tn_content`, allowing approved Production Headquarters members to see editorial items.
- Added the private scheduled-publish function and its one-minute Cron job.
- No existing authentication settings, staff membership records, episode rows, content rows, or private production uploads were modified.
- No new relational tables were created.

## Verification performed

- The scheduled-publish function was tested in a transaction with a temporary due draft; it changed the row to published and set `published_at`, then the test transaction was rolled back.
- Confirmed the artwork bucket exists with public read and a 10 MB image-only upload limit.
- Confirmed the new storage and table policies exist.
- Confirmed Cron job `tn-publish-scheduled-content` is active with a one-minute schedule.
- JavaScript syntax validation was run on the modified front-end files.

## Staff workflow

1. Create or select an episode in Production Headquarters → Episodes & Planning.
2. Add recording, review, deadline or premiere events in Production Headquarters → Production Calendar and associate them with that episode.
3. Open Editorial Studio and create an episode article, segment, perspective or spotlight.
4. Select the matching production episode in the episode relationship field.
5. Upload artwork or enter an existing public image URL; add descriptive alt text.
6. To schedule automatic publication, keep Publication Status set to Draft and set Automatic publish date & time in Tacoma local time.
7. Save. The item appears in the Scheduled publishing queue and is automatically published by the minute worker when due.
8. Review the linked segment list and editorial status in Production Headquarters.

## Operational notes

- The production episode picker is available to active Tacoma Nights staff through the new staff-read policy. Production team members can read editorial items through the new production-team policy.
- The public website still only displays records with `status='published'` through the existing public content RLS policy.
- Artwork uploads are public assets by design. Do not upload private footage, raw recordings or sensitive documents to the artwork bucket.
- The scheduled worker processes up to 100 due draft items per run. Invalid timestamps are excluded using PostgreSQL's input validator, and future items do not block due items from being processed.
- The repository SQL script documents the hosted change. It is not a generated Supabase CLI migration-history entry.
