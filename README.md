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
The proposed migration is at supabase/migrations/202612080001_tn_mission_control_foundation.sql. It introduces new tn_-prefixed tables and RLS policies only. It has NOT been applied. Review it against the existing shared CrowRules database and policies before applying. Provision the first network administrator manually after confirming the Auth user UUID. Never put a service-role key in browser code.

Enable GitHub Pages for branch main, folder root. Public URL: https://crowrulesentertainment-oss.github.io/tacomanights/
