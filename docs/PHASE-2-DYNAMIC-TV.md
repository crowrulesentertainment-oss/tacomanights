# Phase 2 — Dynamic Tacoma Nights Television

## Architecture

The public show hub is static HTML/CSS/JavaScript hosted with the existing GitHub Pages site. Dynamic data is fetched from the current Supabase project, using only the browser-safe publishable key and the public Edge Function endpoints.

### Data sources

| Experience | Source | Visibility |
|---|---|---|
| Upcoming broadcasts | `tacoma-nights-premieres` Edge Function | Public YouTube events only |
| Live broadcasts and chat | `tacoma-nights-premieres` Edge Function | Public live events; chat only when YouTube exposes an active chat ID |
| Episode archive | `tacoma-nights-api?action=episodes` | Public YouTube playlist items and published curated episode records |
| Newsroom articles | `public.tn_content` | Existing RLS permits only published content to public roles |
| Manually scheduled premiere details | `public.tn_content.metadata` | Existing published-content RLS |
| Editorial management | `/control-room/content/` | Existing active `tn_memberships` roles: administrator, producer, editor, moderator |

## YouTube discovery function

Function name: `tacoma-nights-premieres`

- Uses the existing project secret `YOUTUBE_API_KEY`; no API key is shipped to the browser.
- Searches the configured CrowRules TV channel for upcoming and currently live public broadcasts.
- Returns scheduled start times, video IDs, titles, thumbnails, watch URLs and an active live-chat ID when YouTube provides one.
- Uses short public response caching to limit unnecessary YouTube Data API calls.
- Returns an empty, non-sensitive result if the key is not configured or YouTube is temporarily unavailable.
- CORS is restricted to the production GitHub Pages origin and the existing local development origins.

## Content Studio scheduling

No new table or migration is required. Episode metadata is stored in the existing `tn_content.metadata` JSONB column:

```json
{
  "premiere_at": "2027-01-15T19:00:00.000Z",
  "youtube_video_id": "VIDEO_ID_11",
  "live_chat_enabled": true
}
```

The premiere date/time field is interpreted in the Tacoma / America/Los_Angeles timezone regardless of the editor computer's local timezone, then stored as an ISO timestamp. The existing `original`, `spotlight`, and `perspective` content types are used for segments; the public homepage displays published records from those types. No new content-type constraint value is introduced. Public pages read only published rows. Drafts and archived content do not appear in the public premiere or newsroom feeds.

## Public experience

- Homepage: upcoming programming strip with live countdowns.
- Premiere Center: scheduled upcoming broadcasts, active live broadcasts, YouTube watch links and embedded chat when supported.
- Episode Archive: public playlist cards, search by title/description, and year filtering.
- Newsroom: cards for published `article` records.
- Shared responsive CSS styles all dynamic cards and chat panels.

## Security boundaries

- Browser code contains only the public Supabase URL and publishable key.
- No service-role key or YouTube API key is exposed in frontend assets.
- Public database reads rely on existing RLS. The current `tn_content` public SELECT policy permits only rows with `status='published'`.
- Editorial writes remain inside the existing Content Studio and staff membership authorization.
- The YouTube discovery Edge Function is public-read only and does not write to the database.
- No existing auth, membership, RLS, broadcast Studio, OBS, Streamlabs, or bridge behavior is changed.

## Operational checks

1. Confirm `tacoma-nights-premieres` is active in Supabase Edge Functions.
2. Confirm `YOUTUBE_API_KEY` exists in Edge Function secrets.
3. Schedule a public YouTube broadcast on the CrowRules TV channel and confirm it appears on the Premiere Center.
4. Create a published Episode in Content Studio with a future premiere timestamp and confirm the countdown appears.
5. Create a draft Episode and confirm it is not visible publicly.
6. Publish an Article and confirm it appears in the Newsroom.
7. Confirm the archive returns YouTube playlist episodes and the search/year filters work.
8. Start a live broadcast with chat enabled and confirm the live chat iframe appears. If YouTube does not expose an active chat ID, the page continues to link viewers to YouTube instead.
9. Test the public pages on desktop and mobile and verify the browser console has no errors.

## Current limitation

YouTube search discovery can only return public upcoming/live events that YouTube makes discoverable for the channel and API key. The Content Studio schedule is the editorial fallback and can link a scheduled premiere to its video ID before it becomes discoverable through YouTube search.
