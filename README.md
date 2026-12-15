# Tacoma Nights — 2027 New Era

## Branch workflow

- Production branch: `main` (left unchanged).
- Active development branch: `tacomanights-redesign`.
- Public launch shell: `index.html`.
- New homepage workbench: `preview/index.html`.

## Launch behavior

The launch shell counts down to **January 1, 2027 at 12:00 a.m. Pacific Time**. That instant is represented as `2027-01-01T08:00:00Z`, which is midnight in `America/Los_Angeles` on that date. The displayed launch time is formatted explicitly in the `America/Los_Angeles` time zone, regardless of the visitor's device timezone.

At launch, the same root page replaces the countdown with the new-era entry experience. The homepage being developed remains a separate page at `/preview/`, so it can be worked on without disturbing the countdown shell.

## Local preview

Because GitHub Pages currently serves the production branch and production is intentionally not changed during development, these pages are currently in the development branch only. To preview locally, serve the repository root with any static web server and open:

- `/` — countdown experience
- `/preview/` — new homepage workbench

Do not merge to `main` or change the GitHub Pages production source until the launch shell and homepage have been reviewed and approved.

## Next development steps

1. Build out the complete homepage and navigation in `preview/`.
2. Connect approved existing Tacoma Nights content and integrations.
3. Test desktop, mobile, accessibility, and the launch-time transition.
4. Publish the countdown to production when explicitly approved; continue homepage development separately until launch.
