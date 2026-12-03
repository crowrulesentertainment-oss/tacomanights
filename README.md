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
