# Tacoma Nights Network

**The City Has a Voice.**  
A CrowRules Entertainment community television and participation network for Tacoma, Pierce County, the South Sound and beyond.

## Rebuild direction
- Hybrid cinematic streaming + futuristic television network + community platform.
- Network-first homepage.
- Mobile-first, accessible, static HTML/CSS/JavaScript frontend.
- Supabase for authentication, database, moderation and private production storage.
- YouTube for public episodes and premiere playback.

## Network build

The public network portal is available at `network/`; the Broadcast Studio interface is at `studio/`. The local Node.js bridge is in `bridge/`. Start with `docs/broadcast-network-architecture.md` and the OBS / Streamlabs setup guides. The bridge is a local control service, not a public internet endpoint.

## Development status
This repository is undergoing an intentional fresh rebuild. The current `main` branch is the source of truth; legacy public pages are not being restored wholesale.

### Phase 1 — Network foundation
- [x] Establish new rebuild branch
- [x] Define network information architecture
- [x] Create network-first homepage shell
- [x] Establish visual system and accessible navigation
- [ ] Add dedicated public section pages
- [x] Connect verified Supabase public broadcast state
- [ ] Add browser smoke tests

### Phase 1.1 — Integration verification
- [x] Configure browser-safe Supabase project URL and publishable key
- [x] Map existing live-network tables and owner-only RLS policies before using them
- [ ] Verify contributor upload isolation with separate test accounts
- [ ] Verify producer review and assignment workflows
- [ ] Verify YouTube API-backed subscriber count and milestone progression

## Live Studio integration

The Programming workspace manages existing network programs and schedule rows. Media & Playout manages approved queue entries. Broadcast Studio signs in through Supabase Auth and pairs the signed-in session to the local Node bridge. The bridge polls approved queue entries, respects linked program schedule windows, updates queue status, and feeds a shared local browser-source player for OBS Studio and Streamlabs Desktop. OBS can add the browser source on connect; Streamlabs scenes need the source added once manually. See `bridge/README.md` for setup and the required local `.env` values.

## Local preview
Open `index.html` directly for the static shell, or serve this directory with any static web server.

## Configuration
Copy `assets/js/config.example.js` to `assets/js/config.js` and add only browser-safe public configuration. Never put a Supabase service-role key, YouTube private API credential, or other secret in GitHub Pages assets.

For production, prefer GitHub Actions deployment configuration and Supabase Edge Functions for privileged API operations.

## Image credits
The initial Tacoma nightscape uses a Wikimedia Commons photograph:
- “Tacoma downtown at night.jpg” by pfly, CC BY-SA 2.0. Credit and license information: https://commons.wikimedia.org/wiki/File:Tacoma_downtown_at_night.jpg

The Tacoma skyline / waterfront card uses:
- “Tacoma skyline from Thea Foss Waterway.jpg” by Sundodger, released into the public domain by its creator. https://commons.wikimedia.org/wiki/File:Tacoma_skyline_from_Thea_Foss_Waterway.jpg

Review source-page licensing and attribution requirements before replacing, cropping or redistributing imagery.


## Tacoma Nights public show hub

The cinematic multi-page show experience is being built under `shows/` and is linked from the main homepage and Network portal.

- `shows/index.html` — show hub and flagship homepage
- `shows/premieres.html` — premiere center (intentionally shows an unpublished state until real premiere data is scheduled)
- `shows/archive.html` — official Tacoma Nights YouTube playlist embed
- `shows/newsroom.html` — newsroom concept and story-suggestion contact
- `shows/the253.html` — local community and discovery features
- `shows/people.html` — The People's Perspective
- `shows/cool.html` — The Cool Perspective with JonCool123
- `shows/teenager.html` — The Teenager Perspective with Triton Peterson
- `shows/weekly-lineup.html` — The Weekly Lineup: Beyond the Scoreboard with Kenneth WarnerShook
- `shows/golden-crow.html` — Golden Crow Awards concept and category presentation
- `shows/about.html` — show mission and contributor information

Shared responsive styles and navigation behavior live in `shows/assets/css/shows.css` and `shows/assets/js/shows.js`. The initial public build is static HTML/CSS/JavaScript and reuses the existing YouTube archive. Premiere scheduling, CMS publishing, nomination intake, voting, and community submissions require authenticated admin workflows and database integration before they are represented as live functionality. No new Supabase tables or policies are created by this frontend build.


## Phase 2 — Dynamic Tacoma Nights television

The cinematic show hub now consumes the existing Tacoma Nights data services instead of relying only on static placeholder copy.

- Upcoming YouTube programming is discovered by the public Supabase Edge Function `tacoma-nights-premieres`, using the project's server-side `YOUTUBE_API_KEY`. It checks upcoming and currently live public broadcasts; live chat is embedded only when YouTube returns an active live-chat ID.
- The public premiere page includes live countdowns for scheduled broadcasts and links to watch on YouTube.
- The archive page loads published playlist episodes from the existing `tacoma-nights-api?action=episodes` endpoint and provides title search and year filtering.
- Newsroom articles, published segments, and curated episode premiere details load from existing `tn_content` records. Public pages only query `status='published'`; the existing RLS policy remains the visibility boundary.
- The private editorial dashboard remains at `/control-room/content/`. It uses the existing `tn_memberships` staff authorization and `tn_content` table. The composer now has structured premiere date/time, YouTube video ID, and live-chat preference fields stored in the existing JSONB `metadata` column.
- No new database tables, schema changes, or RLS policy changes were made for this phase.

### Scheduling a Tacoma Nights premiere

1. Open `/control-room/content/` and sign in with an active administrator, producer, editor, or moderator membership.
2. Create an Episode, set its status to Published, and enter its YouTube video ID.
3. Set Premiere date & time to the Tacoma-local scheduled time. The dashboard stores the timestamp as ISO 8601 in `metadata.premiere_at`.
4. Save. The public Premiere Center and homepage will display the scheduled episode; the countdown updates every second.
5. When a public YouTube broadcast is discoverable through the YouTube Data API, it is also added automatically. An embedded chat panel appears only when YouTube reports an active chat.

If YouTube discovery reports that it is not configured, add the YouTube Data API key as the Supabase Edge Function secret `YOUTUBE_API_KEY`. Never place that key in `assets/js/config.js` or any browser asset. The manual Content Studio schedule remains available as a fallback.

Implementation details: [Phase 2 dynamic TV guide](docs/PHASE-2-DYNAMIC-TV.md).

## Phase 2.1 — Television programming & editorial automation

Phase 2.1 connects the existing Content Studio and Production Headquarters:

- A unified programming view combines production-calendar events with scheduled editorial publishing.
- Episodes can be associated with segments, articles, perspectives and spotlights through existing `tn_content.metadata`.
- Content Studio supports scheduled publishing in Tacoma / Pacific time.
- A one-minute Supabase Cron worker publishes due draft content automatically.
- Editorial artwork can be uploaded to a dedicated staff-write / public-read image bucket with alt text.
- The Production Headquarters overview shows scheduled, published, in-review and ready-to-publish editorial counts.
- Existing production tables and staff roles are reused; no new content tables were created.

Implementation guide: [Phase 2.1 — Editorial Automation](docs/PHASE-2-1-EDITORIAL-AUTOMATION.md). Hosted SQL script: [database/phase-2-1-editorial-automation.sql](database/phase-2-1-editorial-automation.sql).

## Phase 2.2 — Broadcast-to-archive automation

Completed Tacoma Nights YouTube livestreams are discovered every five minutes by a Supabase Edge Function and staged as private archive records. The producer desk matches broadcasts to planned episodes, generates editable description/chapter drafts, attaches approved linked segments and episode artwork, and requires explicit producer approval before website publication.

- Producer desk: `/control-room/broadcast-archive/`
- Edge Function source: [tacoma-nights-broadcast-archive](supabase/functions/tacoma-nights-broadcast-archive/index.ts)
- Database and Cron SQL: [phase-2-2-broadcast-archive.sql](database/phase-2-2-broadcast-archive.sql)
- Operating guide: [Phase 2.2 — Broadcast Archive](docs/PHASE-2-2-BROADCAST-ARCHIVE.md)

Discovery is restricted to completed public videos whose title includes “Tacoma Nights” because CrowRules TV also carries other programs such as Back Deck Live. Discovery never auto-publishes; producer approval and a separate publish action are required.

## Phase 2.3 — Intelligent episode production & post-production

The Broadcast Archive Desk now accepts producer-imported WebVTT, SRT and TXT transcripts, then generates an editable episode summary, description, source-validated chapter outline, short-form clip ideas and social captions. Transcript contents remain private to the archive record. AI timestamps are retained only when the exact timecode appears in the transcript.

- Database SQL: [phase-2-3-transcript-postproduction.sql](database/phase-2-3-transcript-postproduction.sql)
- Operating guide: [Phase 2.3 — Post-Production](docs/PHASE-2-3-POST-PRODUCTION.md)

YouTube transcript retrieval still requires a separate owner-authorized captions/OAuth integration. This phase supports importing transcripts exported through YouTube Studio or another authorized transcription workflow; it does not claim to download captions automatically or render video clips.


## Phase 2.4 — Automated video clips, highlights & social studio

The producer-only Clip Studio turns approved broadcast clip recommendations into private video projects. Producers upload authorized source files, choose vertical 9:16 / square 1:1 / widescreen 16:9, set in/out points, attach SRT/VTT captions, add branded intro/outro slates and lower thirds, and prepare platform-specific social copy and a planned publishing time.

- Studio: `/control-room/clip-studio/`
- Database SQL: [phase-2-4-video-clips.sql](database/phase-2-4-video-clips.sql)
- Operating guide: [Phase 2.4 — Clip Studio](docs/PHASE-2-4-CLIP-STUDIO.md)
- FFmpeg background worker: [video-worker](video-worker/README.md)

Rendered MP4 files remain private until producer review and approval. The worker is source-ready but must be provisioned as a Render Background Worker with the required secrets; it has not been deployed. Social post scheduling is recorded in the project, but direct platform publishing requires separately authorized platform OAuth/API integrations. YouTube watch URLs are never scraped or treated as source media. Source video uploads use resumable TUS transfers into the existing private bucket. The worker can draft approximate 10-second-block captions through OpenAI `gpt-transcribe` when `OPENAI_API_KEY` is configured; producer review remains mandatory.
