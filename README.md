# Tacoma Nights

Your City. Your Stories. Your Voice.

Independent community storytelling from Tacoma, Pierce County and the South Sound.

## Public site
Home, shows, current episode, archive, Back Deck Live, community, partnerships, Golden Crow Awards, shop and remote host application.

## Mission Control
Login: /studio/login.html
Executive Command: /studio/index.html
Department workspace: /studio/department.html?dept=production
Episode Workspace: /studio/episode.html
Production Board: /studio/production-board.html
Programming Calendar: /studio/programming-calendar.html
Recording Sessions: /studio/recording-sessions.html
Talent & Creator Center: /studio/talent-center.html
Contributor Home Dashboard: /studio/contributor-home.html
Contributor Welcome Portal: /studio/onboarding.html
Communication Center: /studio/communication-center.html
Notification & Alert Center: /studio/notifications.html
Automated Reminder Engine: managed from the Notification & Alert Center
Scheduler Health & Automation Monitor: /studio/scheduler-monitor.html
Automation Incident & Recovery Center: /studio/automation-incidents.html
System Reliability & Continuity Command Center: /studio/reliability-command.html
Disaster Recovery Drills & Continuity Exercises: /studio/continuity-exercises.html
Corrective & Preventive Action / Risk Register: /studio/capa-risk.html

Mission Control is currently an interface foundation. Authentication and database-backed workflows are not active until the migration is reviewed and applied, the public Supabase anon key is configured, and an initial administrator is provisioned. The public preview contains no private production records. Do not treat noindex as an access-control mechanism.

## Established programming
1. The People's Perspective — With the People
2. The Teenager Perspective — With Triton Peterson
3. The Cool Perspective — With JonCool
4. The Weekly Lineup: Beyond the Scoreboard — With Kenneth WarnerShook

Back Deck Live is a separate companion program. Season 2 premiere target: Friday, January 15, 2027 at 7 PM Pacific. Golden Crow Awards inaugural program target: 2029.

Current contributor opportunities are volunteer-based and unpaid. Future paid opportunities are not guaranteed. Early community partnerships are collaboration-first; no initial sponsorship or payment request.

## Technology
Static HTML, CSS and JavaScript on GitHub Pages. Existing CrowRules Supabase project: cevylpnoexugwgygvtgu. Official Tacoma Nights YouTube playlist: PLKfh6Jm08P-c. Fourthwall storefront URL is not yet configured.

## Supabase setup — review required
The proposed SQL migrations are stored under `supabase/migrations/` and must be reviewed against the shared CrowRules Supabase project before applying, in numeric order:

- `202612080001_tn_mission_control_foundation.sql`
- `202612080002_tn_episode_workspace.sql`
- `202612080003_tn_recording_sessions.sql`
- `202612080004_tn_talent_center.sql`
- `202612080005_tn_contributor_onboarding_portal.sql`
- `202612080006_tn_communication_center.sql`
- `202612090007_tn_notification_center.sql`
- `202612090008_tn_automated_reminder_engine.sql`
- `202612090009_tn_scheduler_health_monitor.sql`
- `202612090010_tn_automation_incident_recovery.sql`
- `202612090011_tn_system_reliability_continuity.sql`
- `202612090012_tn_disaster_recovery_exercises.sql`
- `202612090013_tn_capa_risk_management.sql`

Together these add the production, episode, talent, contributor, communication and notification workflows; the 15-minute reminder scheduler; the coordinator-only scheduler monitor, and a private incident register with an append-only event timeline and manager-authorized recovery workflow; plus a service dependency register, operator-verified health history and business continuity playbooks. Migration 011 starts all component states as unknown and does not claim live telemetry, automated probing, or predictive failure probabilities. RTO/RPO values are planning targets, not guarantees. Migration 009 reads native Supabase Cron execution history through a protected health RPC and schedules 90-day retention for this reminder engine's run history. The monitor does not expose raw cron tables or recipient delivery records. Email/SMS/push delivery is not enabled.

Migration 012 adds six facilitator-led disaster recovery scenarios, exercise scheduling, step outcomes, append-only exercise events and after-action reports. Migration 013 adds a private risk register, accountable risk ownership, CAPA cases, corrective/preventive action plans, independent action verification, mandatory closure evidence and an append-only event history. Risk acceptance requires a documented rationale and expiry date; CAPA closure requires all non-cancelled actions to be verified. It does not run live probes, restore backups, interrupt services or perform failover. Technical exercises require a separately authorized safe environment. Migration 010 does not retry failed jobs automatically; it records and tracks recovery work. Manual retry is intentionally excluded until idempotency and safe replay behavior are proven. These migrations have **not** been applied to the shared Supabase project. Apply them only after review, in numeric order, and verify each migration before proceeding. Provision the first network administrator manually after confirming the Auth user UUID. Never put a service-role key in browser code.

Enable GitHub Pages for branch main, folder root. Public URL: https://crowrulesentertainment-oss.github.io/tacomanights/


## 2027 community launch preview (feature branch)
Branch: `tacoma-nights-2027-launch`

- Cinematic first-visit opening sequence with a raven emblem, skip control and replay button.
- Live countdown to January 1, 2027 at midnight Pacific Time; the countdown changes to a launch message at zero.
- Homepage launch messaging and new community discovery cards.
- New public routes: `watch.html`, `the-253.html`, `newsroom.html`, `spotlight.html`, `live-chat.html`, `about.html`, and `perspectives/` with dedicated pages for all four established segments.
- The Perspectives directory reads `assets/data/segments.json`; future segments can be added to that registry and use the generic `perspectives/segment.html?slug=...` detail template.
- Updated Partnerships & Sponsorships inquiry page.
- Responsive shared launch styles and sitewide navigation/footer links.

### Current integration boundaries
- Event, newsroom, spotlight and partnership forms currently prepare an email draft to the CrowRules contact address. They do not insert records into Supabase and do not publish submissions automatically.
- The multi-channel Live Chat page is a channel-directory preview. Persistent member chat, authentication, moderation and message storage are not activated by this branch.
- Watch uses the existing Tacoma Nights YouTube video reference and provides an official YouTube Live Chat embed. YouTube availability depends on the stream being live and chat being enabled.
- The existing public Supabase configuration has an empty anon key. No secret key was added and no database migration was applied.
- The opening uses a cinematic photographic background and an inline raven graphic; it respects reduced-motion settings and can be skipped or replayed.

This branch is a preview build and is not published to GitHub Pages. Review the pages and integration boundaries before merging or changing the Pages publishing branch.


## V3.0 experience upgrade

The V3.0 layer refreshes the public website and Mission Control presentation while preserving existing page content, routes, production tools, Supabase configuration boundaries and role/access logic. Public pages load the shared V3 design system and progressive-enhancement script through the shared site loader. Mission Control pages load a separate V3 visual layer through the existing studio loader. The public experience adds responsive cinematic styling, clearer hierarchy, accessible navigation styling, scroll progress, reduced-motion-aware reveal effects, back-to-top control and quick-access links on the homepage. These presentation changes do not activate database-backed features, authentication, email delivery, chat persistence or publication workflows. Supabase migrations remain review-and-approval gated.


## V3.1 live community and programming

V3.1 loads the Supabase publishable key from the public configuration and reads only existing public datasets protected by the project's current RLS policies. Public modules display the featured Tacoma Nights video, future published premiere announcements, published Back Deck Live episodes, approved public crew profiles, published public events, and published community hub listings. Public event, newsroom story, and spotlight forms now write into their existing moderated submission tables; contributor applications use the existing Tacoma Nights interest-submission table. Public submissions remain pending review and are never published automatically. The UI refreshes public content periodically. No new tables, policies, grants, secrets, or database migrations were created. Current database inspection found no published public community events or community hub listings; those pages show honest empty states until an editor approves submissions.
