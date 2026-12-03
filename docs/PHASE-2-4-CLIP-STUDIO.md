# Phase 2.4 — Automated Video Clips, Highlights & Social Publishing Studio

## Delivered on tacomanights-redesign

- Producer-only Clip Studio at `/control-room/clip-studio/`.
- Clip recommendations can prefill title, hook and source timestamps from the broadcast archive.
- Authorized source video and optional subtitle files upload into the existing private `tn-production-private` bucket under the signed-in producer's folder.
- Project controls for 9:16, 1:1 and 16:9 output, clip in/out points, lower-third text, branded intro/outro slates, captions, platform copy and a planned social time.
- Database-backed queue and lifecycle: draft → queued → rendering → needs_review → approved/scheduled → published. Failed and cancelled states are retained for operations.
- Atomic queue claiming with PostgreSQL `FOR UPDATE SKIP LOCKED` and delayed retry eligibility.
- Worker retries transient render failures with exponential backoff (30s, then 60s) and marks a project failed after three attempts.
- Clip duration validation runs before caption generation.
- FFmpeg worker source in `video-worker/` for MP4/H.264/AAC rendering, captions, intro/outro and lower thirds.
- Oracle Cloud deployment profile for Ubuntu 24.04 Arm64, system FFmpeg, systemd service supervision, and root-only secret configuration.

## Architecture

The worker is a private outbound-only queue consumer on an OCI Ampere A1 Ubuntu VM. It polls the existing Supabase/Postgres queue, claims one eligible job, obtains a short-lived signed URL for authorized source media, renders locally, uploads the result to the existing private bucket, and updates the job to `needs_review`. No public worker endpoint or additional queue product is required.

The worker uses Ubuntu's `/usr/bin/ffmpeg` instead of an npm-bundled FFmpeg binary so it runs on Oracle's Arm64 A1 architecture.

## Security

- RLS uses the existing `public.tn_is_staff()` authorization helper.
- No service-role key is placed in frontend JavaScript or the repository.
- Source and rendered files remain in `tn-production-private`.
- Worker credentials belong only in `/etc/tacoma-nights-worker.env` on the VM, owned by root with mode 600.
- Worker runs as the unprivileged `tnworker` Linux account and is not exposed to inbound public traffic.
- Source video must be owned by CrowRules or explicitly authorized. YouTube watch links are not downloaded or scraped.

## Operational activation still required

The Oracle deployment files and instructions are committed, but no Oracle account, VM, network, firewall rule, or worker process has been created. The worker is not running. Before activation:

1. Create an OCI Ampere A1 instance that is explicitly marked Always Free, in the account home region. Current official allowance: 1,500 OCPU-hours and 9,000 GB-hours monthly (equivalent to 2 OCPUs and 12 GB RAM continuously); capacity is not guaranteed.
2. Apply and verify the current `database/phase-2-4-video-clips.sql` migration, including `next_attempt_at` and the service-role-only claim function.
3. Install Node.js 22, FFmpeg and DejaVu fonts; deploy the branch and install npm dependencies.
4. Configure Supabase URL, service-role key and database connection string in the root-only environment file. Add OpenAI key only if automatic captions are needed.
5. Enable the systemd service and verify a test render from an authorized source file.

Do not create paid resources or upgrade the Oracle account to Pay As You Go solely for this setup without reviewing the billing implications. Oracle Always Free capacity is subject to regional availability and account policies; it is not a production uptime guarantee.

## Social publishing boundary

The UI records planned social schedules and tracks producer-confirmed publication. It does not directly publish to Instagram, Facebook, TikTok or YouTube; that requires each platform's approved API integration, OAuth permissions and publishing review.

## References

- Oracle Always Free: https://www.oracle.com/cloud/free/
- Oracle Always Free resource limits: https://docs.oracle.com/en-us/iaas/Content/FreeTier/freetier_topic-Always_Free_Resources.htm
- Worker deployment and service management: `video-worker/README.md`


## Operational readiness update

The retry/backoff migration is applied in Supabase as `20261203112002_phase_2_4_clip_retry_backoff_ops` and tracked in `database/phase-2-4-clip-retry-backoff-ops.sql`. Live schema inspection confirmed `next_attempt_at`, `render_started_at`, `render_finished_at`, and `last_error_at`; queue indexes; staff-only table policies; and the private `private.tn_claim_clip_project()` function. Its execute grant is present for `service_role` (and the database owner). The function atomically claims one due job using `FOR UPDATE SKIP LOCKED`, increments attempts, and records render start time.

Producer monitoring now refreshes every 15 seconds while the page is visible and supports manual refresh. Project cards show attempt counts, render start/finish, last error time, scheduled retry time, and a warning for renders running longer than 30 minutes. Manual retry resets the attempt counter and retry timestamps so a job that exhausted its automatic attempts can be deliberately requeued. Failed uploads now attempt to remove partial source and caption objects.

The worker now records render completion and failure timestamps, clears retry scheduling on success, and logs a database state-update failure rather than silently ignoring it.

### Validation boundary

- Verified live: retry migration history, required columns, indexes, RLS policies, claim-function definition and grants, private storage bucket configuration.
- Verified in source: frontend JavaScript syntax, worker lifecycle timestamp updates, manual retry reset, and producer queue monitoring.
- Not yet verified end-to-end: browser upload against a real producer session, queue claim from a running worker, FFmpeg render on an Arm64 VM, private MP4 upload, signed preview playback, and approval/publish lifecycle. These require an active worker and a producer-authorized test video.
- No Oracle VM or paid compute service has been provisioned or started.
