# Golden Crow Awards — Public Website

Standalone public-facing awards website for CrowRules Entertainment, hosted in the Tacoma Nights repository.

## Pages
Home, About, Nominations, Voting, Award Show, Judges, Categories, Rules & Eligibility, Nominees, Winners Circle, Archives, Hall of Fame, Red Carpet, Presenters, Performances, Newsroom, Awards Calendar, FAQ and Contact.

## Current implementation
- Responsive shared navigation and cinematic dark/gold visual system.
- Tacoma/PNW-inspired awards presentation and 2027 inaugural-edition messaging.
- Proposed category catalog and public information pages.
- Nomination form preview with browser-side validation only. It does not transmit or store personal information.
- Voting, judges and ceremony pages remain informational until secure workflows are connected.

## Image sources
- Tacoma waterfront with Mount Rainier: William Jacobs, Pexels photo 33980998.
- Raven portrait: Jim Wilce, Pexels photo 15295166.
- Additional Tacoma waterfront / city imagery: Visit Pierce County and Marriott Tacoma Downtown image assets.

## Supabase integration
The existing Tacoma Nights Supabase project already has community_golden_crow_* tables and related Mission Control workflows. This public-site build does not alter the database. Public nomination submission requires an explicit guest-submission policy and an RLS-safe backend path; do not bypass the existing member-only nomination insert policy. Never expose service-role or secret keys in public browser code.

## Deployment
Designed for GitHub Pages under /golden-crow-awards/ in the Tacoma Nights repository.
