# Phase 2.4 — Automated Video Clips, Highlights & Social Publishing Studio

## Delivered on tacomanights-redesign

- Producer-only Clip Studio at `/control-room/clip-studio/`.
- Clip recommendations can prefill title, hook and source timestamps from the broadcast archive.
- Authorized source video and optional subtitle files upload into the existing private `tn-production-private` bucket under the signed-in producer's folder.
- Project controls for 9:16, 1:1 and 16:9 output, clip in/out points, lower-third text, branded intro/outro slates, captions, platform copy and a planned social time.
- Database-backed queue and lifecycle: draft → queued → rendering → needs_review → approved/scheduled → published. Failed and cancelled states are retained for operations.
- Private rendered outputs with short-lived producer download links.
- Atomic queue claiming with PostgreSQL `FOR UPDATE SKIP LOCKED` and delayed retry eligibility.
- Worker retries transient render failures with exponential backoff (30s, then 60s) and marks a project failed after three attempts.
- Clip duration validation now occurs before caption generation, preventing the automatic-caption render path from reading an uninitialized duration.
- FFmpeg worker source in `video-worker/` for MP4/H.264/AAC rendering, captions, intro/outro and lower thirds.

## Security

- RLS uses the existing `public.tn_is_staff()` authorization helper.
- No service-role key is placed in frontend JavaScript.
- Source and rendered files remain in `tn-production-private`.
- Worker credentials are expected only as Render environment secrets.
- Source video must be owned by CrowRules or explicitly authorized. YouTube watch links are not downloaded or scraped.

## Operational activation still required

The Supabase schema is live, and the static studio is committed. The Render background worker is source-ready but has not been provisioned or deployed. The source now includes bounded retries and a fix for automatic-caption duration initialization. Configure `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` and `DATABASE_URL` as Render secrets, then create a Background Worker using the instructions in `video-worker/README.md`. Render service creation can incur charges and is intentionally left for explicit approval.

The current UI records a planned social schedule and tracks producer-confirmed publication. It does not directly publish to Instagram, Facebook, TikTok or YouTube; that requires each platform's approved API integration, OAuth permissions and publishing review.

## Storage note

The existing bucket policies permit production members to upload within their own user-ID folder and staff editors/admins to read/manage according to the existing production policy. Large video uploads should use resumable TUS uploads in a later enhancement if the standard browser upload is not reliable at the chosen file sizes.
