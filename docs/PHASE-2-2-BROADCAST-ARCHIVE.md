# Phase 2.2 — Broadcast-to-Archive Automation

## What is live

The Tacoma Nights Supabase project now has a dedicated Broadcast Archive intake and producer review workflow.

### 1. Completed YouTube broadcast detection

- New Edge Function: `tacoma-nights-broadcast-archive`.
- Uses the existing YouTube Data API key stored in Supabase Edge Function secrets.
- Resolves the CrowRules TV channel's uploads playlist, reads its latest 50 uploads, and fetches the video metadata.
- Keeps only public videos with YouTube live-stream `actualEndTime` metadata whose title explicitly contains `Tacoma Nights`. This is intentional because CrowRules TV also carries Back Deck Live and other programming.
- Uses three low-cost YouTube Data API read calls per scan instead of the high-quota `search.list` endpoint.
- Supabase Cron invokes discovery every five minutes.
- A database-atomic four-minute cooldown prevents repeated public requests from consuming YouTube quota.
- Discovery is idempotent by YouTube video ID. Existing producer decisions are not overwritten.

### 2. Episode matching

The scanner attempts two conservative matches against `tn_production_episodes`:

1. Exact normalized episode title.
2. A unique nearest planned premiere within 36 hours of the actual broadcast start.

Uncertain broadcasts remain unmatched. Producers can manually select the correct episode in the Broadcast Archive Desk. The matched episode relationship is saved on the archive record.

### 3. Editorial draft generation

A producer can request a draft episode description and chapter outline.

- Uses the configured OpenAI Edge Function secret `OPENAI_API_KEY`.
- The generated description and outline are draft material only.
- AI is instructed not to invent facts, guests, quotes or chapter timestamps.
- If the YouTube description contains actual timestamped chapters, those timestamps may be retained; otherwise chapter entries are untimed suggestions with null timestamps.
- Producers can edit the generated description and chapter JSON before approval.

### 4. Producer approval and publication

The archive workflow is:

`discovered → matched → needs_review → approved → published`

- A broadcast must be matched to a production episode.
- Description and chapter outline must exist before approval.
- Only an active administrator, producer or editor can use the review actions.
- Approval records the staff user and approval timestamp.
- Publishing is a separate explicit action. Only approved records can be published.
- The publish action creates a `tn_content` episode record with `status='published'`, a YouTube video URL, artwork, chapter outline, episode relationship and linked approved segments.
- Public website pages read the published `tn_content` record. Discovery never publishes automatically.

### 5. Approved segments and artwork

When the producer publishes an episode, the function attaches published original segments, spotlights and perspectives already linked to that production episode through `tn_content.metadata.production_episode_id`.

It uses existing episode artwork when available; otherwise it uses the YouTube thumbnail. The resulting public episode includes the linked segment list and chapter outline in its metadata and editorial body.

### 6. Producer dashboard

Open **Production Headquarters → Post-Production → Archive Desk**, or use the direct route:

`/control-room/broadcast-archive/`

The desk includes:
- Manual YouTube scan.
- Discovered, needs-review, approved and published counts.
- Status filtering.
- Production episode matching.
- AI draft generation.
- Editable description and chapter outline.
- Approve, publish and ignore actions.
- YouTube watch links and broadcast timing.
- Staff-only episode artwork upload with descriptive alt text.

The Content Studio also links to the Broadcast Archive Desk.

### 7. Public archive

The public Tacoma Nights episode archive now merges:
- The existing official YouTube playlist archive.
- New producer-approved `tn_content` episodes.

Published entries display chapter outlines and linked approved segments. Existing playlist entries remain available.

## Database and security

- New table: `public.tn_broadcast_archive`.
- New private cooldown table: `private.tn_broadcast_archive_sync_state`.
- New RPC: `public.tn_claim_broadcast_archive_sync()`, executable only by `service_role`.
- RLS is enabled on the archive table. Authenticated staff can read; anonymous users cannot.
- Producer actions validate the Supabase bearer token and an active `tn_memberships` role.
- The Edge Function has JWT gateway verification disabled only because the scheduled discovery call is server-to-server; producer actions enforce their own user authentication and authorization in the function.
- The scheduled discovery action can only scan the configured channel and create/update private discovered records. It cannot approve, publish, or change editorial content.
- No service-role key is placed in GitHub Pages or browser code.

## Verification

- Edge Function deployed and returned HTTP 200 for live YouTube scans.
- The first broad scan detected six completed CrowRules TV streams. Those were Back Deck Live, not Tacoma Nights, and were marked ignored.
- Discovery was tightened to require `Tacoma Nights` in the video title and an actual YouTube live-stream end timestamp.
- The corrected uploads-playlist scan discovered four Tacoma Nights broadcasts and left them private in the `discovered` queue. The six Back Deck Live records remain `ignored`.
- The cron schedule is every five minutes.
- Public archive JavaScript and producer dashboard JavaScript passed syntax validation.
- No broadcasts have been approved or published by this automation; producer approval remains required.

## Operational notes

- Only the latest 50 public channel uploads are checked per scan. A video must have YouTube live-stream `actualEndTime` metadata and a title containing “Tacoma Nights”. If a future Tacoma Nights broadcast uses a title without those words, it will need a title convention update or manual intake.
- AI generation requires the existing `OPENAI_API_KEY` Edge Function secret to be configured. If it is missing, the generation action will return a clear configuration error.
- YouTube's API only returns chapter timestamps when they are present in the source metadata/description. AI-suggested outline entries are not represented as verified timestamps.
- The first test scan found Back Deck Live content because both shows share CrowRules TV. Those records are preserved as ignored audit entries and are not exposed on the Tacoma Nights public archive.
