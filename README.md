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
The proposed migrations are at supabase/migrations/202612080001_tn_mission_control_foundation.sql, supabase/migrations/202612080002_tn_episode_workspace.sql, and supabase/migrations/202612080003_tn_recording_sessions.sql, and supabase/migrations/202612080004_tn_talent_center.sql, and 202612080005_tn_contributor_onboarding_portal.sql, plus 202612090007_tn_notification_center.sql and 202612090008_tn_automated_reminder_engine.sql and 202612090009_tn_scheduler_health_monitor.sql. Together they introduce new tn_-prefixed tables, seed the four core shows and Season 2, add episode script and media-rights records, add recording sessions with participant, attendance, location, and equipment-checklist records, and add private talent profiles, contributor applications and manager-controlled onboarding plans, plus contributor self-read access and append-only, versioned orientation acknowledgements. The contributor home dashboard reads only the signed-in member's assigned tasks, session participant entries and private notifications. Migration 006 adds participant-only conversations, append-only messages, read receipts and coordinator-created threads, with a supervised-communication flag for youth safeguards. Migration 007 adds private notification categories, personal preferences, coordinator announcements and event-driven in-app alerts for assignments, recording invitations and schedule changes, approvals, and private messages. Deadline date changes are alerted; Migration 008 adds a 15-minute Supabase Cron reminder engine for configurable task/session lead alerts and recurring overdue-task reminders, with per-user timezone-aware quiet hours and deduplication. The engine requires pg_cron and migrations 001–008 to be applied; it is not live until then. Migration 009 adds a coordinator-only scheduler monitor backed by Supabase Cron run history, a protected health RPC and 90-day history retention for the Tacoma Nights reminder jobs. Email/SMS/push delivery is not enabled. The first Communication Center release uses manual refresh; realtime delivery, email/push notifications and message editing/deletion are not enabled. They have NOT been applied. Apply them in numeric order only after reviewing them against the existing shared CrowRules database. Review it against the existing shared CrowRules database and policies before applying. Provision the first network administrator manually after confirming the Auth user UUID. Never put a service-role key in browser code.

Enable GitHub Pages for branch main, folder root. Public URL: https://crowrulesentertainment-oss.github.io/tacomanights/
