# Phase 2.3 — Intelligent Episode Production & Post-Production

## What is implemented

Phase 2.3 extends the Phase 2.2 Broadcast Archive Desk with transcript-driven editorial preparation. It reuses the existing `tn_broadcast_archive` record and the existing `tn_content` publishing pipeline.

### 1. Transcript import

In Production Headquarters → Post-Production → Broadcast Archive Desk, staff can:
- Paste transcript text directly.
- Upload a WebVTT (`.vtt`), SubRip (`.srt`) or plain-text (`.txt`) transcript.
- Preserve source timestamps embedded in the transcript.
- Save a private transcript to the archive record.

Limits: 180,000 characters per transcript; browser upload limit 1 MB. Transcript import is restricted to active Tacoma Nights administrators, producers and editors.

**Important YouTube limitation:** the current YouTube Data API key used for broadcast discovery does not provide downloadable caption text. The project does not yet have a YouTube owner OAuth connection for caption downloads. Therefore Phase 2.3 supports transcript import and processing, not automatic transcript retrieval from YouTube. Producers can export captions/transcripts from YouTube Studio or another authorized transcription workflow and import them here.

### 2. Transcript analysis

The Edge Function uses the configured `OPENAI_API_KEY` and `OPENAI_MODEL` (default `gpt-4.1-mini`) to prepare:
- Episode summary.
- Public episode description.
- Five to twelve chapter suggestions.
- Three to eight short-form clip candidates.
- Two social captions.

Transcript contents are treated as untrusted source material, not instructions. The model is told not to invent facts, guests, quotes, events or timestamps.

### 3. Timestamp validation

AI output timestamps are not accepted blindly:
- Source timecodes are extracted from the imported transcript.
- A chapter timestamp is retained only if the exact timestamp token exists in the transcript.
- A clip receives both start and end timestamps only when both tokens exist in the source.
- Without source timecodes, all suggested timestamps are forced to null.

Editors must still review clip boundaries and chapter choices. The system does not estimate timecodes or claim that a suggested clip is a rendered video.

### 4. Editorial and social package

The producer desk displays the episode summary, chapter outline, clip ideas, hooks, rationale, suggested platforms and social captions.

Clip recommendations are editorial suggestions only. They do not download, trim, render or publish video clips. Actual clip editing/export remains a human post-production task.

### 5. Publication behavior

The existing Phase 2.2 producer approval and explicit publish action remain in place. Transcript analysis resets any previous approval and returns the record to review when it is matched to a production episode.

The approved episode publication carries:
- Episode summary and description.
- Chapter outline.
- Existing approved segments linked to the production episode.
- Existing producer-approved artwork.
- Editorial clip recommendations and social copy metadata.

The raw transcript is retained on the private broadcast archive record and is not copied into the public episode content record.

### 6. Database changes

Added to `public.tn_broadcast_archive`:
- `transcript_text`
- `transcript_source`
- `transcript_updated_at`
- `editorial_summary`
- `clip_recommendations` (JSONB)
- `social_copy` (JSONB)

No new public tables, Auth providers, or storage buckets were created. Existing RLS remains enabled; the Edge Function checks active staff membership before reading or modifying archive records.

### 7. Verification and operational requirements

- Transcript columns were added to the existing Supabase archive table.
- Edge Function deployed with transcript save and analysis actions.
- Timestamp validation is enforced server-side after AI generation.
- Browser archive JavaScript passed syntax validation.
- AI analysis requires `OPENAI_API_KEY`; it should be configured as a Supabase Edge Function secret, never in browser JavaScript or GitHub.
- Frontend changes remain on `tacomanights-redesign`; main was not changed.
- No real broadcast transcript was uploaded or processed during implementation, so end-to-end AI output quality still requires a producer test with an actual transcript.
