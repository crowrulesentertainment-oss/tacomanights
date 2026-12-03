# Tacoma Nights video rendering worker — Oracle Cloud

This Node.js worker consumes `tn_clip_projects` rows in `queued` state, claims jobs atomically through `private.tn_claim_clip_project()`, downloads authorized source media from the private `tn-production-private` bucket using short-lived signed URLs, renders MP4 with FFmpeg, uploads the result to private storage, and moves the project to `needs_review`.

## Oracle Always Free target

Use an **OCI Ampere A1 (Arm64) Ubuntu 24.04** VM in the account's home region. Oracle's current Always Free allowance is up to 1,500 OCPU-hours and 9,000 GB-hours monthly (equivalent to 2 OCPUs and 12 GB RAM continuously). Actual capacity depends on region and availability. Create only resources explicitly marked Always Free; do not select paid shapes or storage.

Official references:
- https://www.oracle.com/cloud/free/
- https://docs.oracle.com/en-us/iaas/Content/FreeTier/freetier_topic-Always_Free_Resources.htm

A1 is Arm64. This worker therefore uses the system FFmpeg binary installed by Ubuntu rather than the npm `ffmpeg-static` package, whose prebuilt binary availability is platform-dependent.

## VM preparation

1. Create an Ubuntu 24.04 Arm64 VM using an Always Free-eligible A1 shape (start with 1 OCPU / 6 GB; increase only within the free allowance).
2. Attach an SSH public key. Do not enable password SSH.
3. Configure the VCN security list/network security group to allow inbound TCP 22 only from your trusted IP. The worker needs outbound HTTPS (443) to Supabase Storage and OpenAI (if AI captions are enabled), plus outbound PostgreSQL connectivity to the configured Supabase database endpoint.
4. SSH into the VM and install Node.js 22, FFmpeg, Git and DejaVu fonts:
   ```bash
   sudo apt-get update
   sudo apt-get install -y ca-certificates curl git ffmpeg fonts-dejavu-core
   curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
   sudo apt-get install -y nodejs
   node --version
   ffmpeg -version
   ```
5. Create a dedicated service account and deploy the branch:
   ```bash
   sudo useradd --system --create-home --home-dir /var/lib/tnworker --shell /usr/sbin/nologin tnworker
   sudo mkdir -p /opt/tacoma-nights
   sudo git clone --branch tacomanights-redesign --depth 1 https://github.com/crowrulesentertainment-oss/tacomanights.git /opt/tacoma-nights
   sudo chown -R tnworker:tnworker /opt/tacoma-nights
   cd /opt/tacoma-nights/video-worker
   sudo -u tnworker npm install --omit=dev
   ```

## Secrets and service

Create `/etc/tacoma-nights-worker.env` as root with these values. Never commit this file or paste secrets into GitHub:
- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY` — service-role key, stored only on this VM
- `DATABASE_URL` — Supabase PostgreSQL connection string
- `OPENAI_API_KEY` — optional; only needed for automatic draft captions
- `FFMPEG_PATH=/usr/bin/ffmpeg`

Set permissions:
```bash
sudo chown root:root /etc/tacoma-nights-worker.env
sudo chmod 600 /etc/tacoma-nights-worker.env
```

Install the supplied systemd unit:
```bash
sudo cp /opt/tacoma-nights/video-worker/deploy/tacoma-nights-worker.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now tacoma-nights-worker
sudo systemctl status tacoma-nights-worker
sudo journalctl -u tacoma-nights-worker -f
```

After updating code, run `git -C /opt/tacoma-nights pull --ff-only origin tacomanights-redesign`, then `sudo -u tnworker npm install --omit=dev` in `video-worker` and restart the service.

## Queue and retry prerequisite

Apply the current `database/phase-2-4-video-clips.sql` migration to the existing Supabase project before activating the worker. It adds `next_attempt_at` and the service-role-only atomic claim function. Confirm the migration is applied and the claim function is executable by the service role before starting the service.

## Worker behavior

- MP4/H.264/AAC, fast-start metadata
- Vertical 9:16 (1080×1920), square 1:1 (1080×1080), widescreen 16:9 (1920×1080)
- Optional uploaded SRT/VTT captions or AI-generated draft captions burned into video; producer review required
- CrowRules intro/outro slates and Tacoma Nights lower-third branding
- Private output; producer review and approval remain required
- One render at a time on the VM; queue polling and retry backoff are handled by the worker
- SIGTERM/SIGINT stops new claims and lets the current render finish

## Security and operations

- Keep the service-role key and database URL in the root-owned environment file only.
- Do not expose the worker through a public HTTP port. It is an outbound-only queue consumer.
- Keep SSH restricted to a trusted source IP; use SSH keys.
- Use the VM's attached boot volume only for OS/runtime and temporary render files. Do not copy production media into a public bucket.
- Monitor disk usage and logs. Temporary job files are removed after each render.
- Oracle can reclaim idle Always Free compute resources under its free-tier policies; this is not a contractual production SLA. Maintain backups and be prepared to recreate the VM.
- Stay within the free eligible shape/storage/network allowances. Oracle may charge for resources outside those limits.
- Source video must be owned by CrowRules or explicitly authorized for editing and distribution. YouTube watch URLs are never downloaded or scraped.
