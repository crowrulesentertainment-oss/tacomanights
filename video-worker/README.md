# Tacoma Nights video rendering worker

This worker consumes `tn_clip_projects` rows in `queued` state, claims them atomically through `private.tn_claim_clip_project()`, downloads source media from the private `tn-production-private` bucket using short-lived signed URLs, renders an MP4 with FFmpeg, uploads the result back to the private bucket, and moves the project to `needs_review`.

## Required Render environment variables

- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY` — Render secret only; never commit or expose to the browser
- `DATABASE_URL` — direct or pooler PostgreSQL connection string stored as a Render secret
- `OPENAI_API_KEY` — optional Render secret for automatic caption generation when a project has no uploaded SRT/VTT file

The worker requires outbound access to Supabase Storage and PostgreSQL. It uses a short polling loop and handles SIGTERM by finishing the current render before exiting. Render failures are retried up to three total attempts with a 30-second then 60-second delay; after the final attempt the project is marked `failed` for producer attention. The queue migration adds `next_attempt_at`, so apply the updated `database/phase-2-4-video-clips.sql` to the existing Supabase project before activating this worker.

## Render service setup

Create a **Background Worker** from this repository, branch `tacomanights-redesign`, root directory `video-worker`, build command `apt-get update && apt-get install -y fonts-dejavu-core && npm install --omit=dev`, start command `npm start`. Add the three secrets above in the Render dashboard. The worker is intentionally not provisioned automatically because Render service creation may incur charges and requires credentials/secret configuration.

## Rendering behavior

- MP4/H.264/AAC, fast-start metadata
- Vertical 9:16 (1080×1920), square 1:1 (1080×1080), widescreen 16:9 (1920×1080)
- Optional uploaded SRT/VTT captions or AI-generated draft captions burned into the video. AI captions use `gpt-transcribe` and are timed in 10-second blocks, so producer review is required.
- CrowRules intro/outro slates and Tacoma Nights lower-third branding
- Private output; producer review and approval remain required

Source video must be owned by CrowRules or explicitly authorized for editing and distribution. YouTube watch URLs are never treated as source files. The maximum clip range is 600 seconds. Large uploads use the private Supabase bucket; configure its maximum file size appropriately in Supabase Storage.