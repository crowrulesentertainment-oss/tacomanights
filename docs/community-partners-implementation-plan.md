# Tacoma Nights Community Partners — implementation plan

**Target base:** `tacomanights-redesign`  
**Inspected base commit:** `e89675c91fdf3c8548f120e3ac7d3580fa7740bd`  
**Implementation branch:** `community-partners-redesign`  
**Status:** Planning baseline; no production deployment or live schema changes are part of this document.

## 1. Product definition

Build **Tacoma Nights Community Partners** as a first-class part of the Tacoma Nights V3 community experience. It is a free, curated network for eligible nonprofits, schools, neighborhood groups, public-interest organizations, and community initiatives across Tacoma, Pierce County, and the South Sound.

The network has three connected surfaces:

1. **Public discovery:** approved organization directory, profiles, stories, events, opportunities, and Community Partner features.
2. **Organization self-service:** invited organization representatives manage their public profile and submit material through a secure partner portal.
3. **Tacoma Nights operations:** existing staff Community Desk handles applications, organization verification, moderation, editorial decisions, notifications, and production handoffs.

Participation does not guarantee coverage, publication, endorsement, or broadcast airtime. Tacoma Nights retains editorial discretion. The program should clearly distinguish an approved directory listing from an editorial endorsement.

## 2. What already exists on the target branch

The implementation must reuse these verified branch assets and conventions:

| Existing asset | Current role | Integration decision |
|---|---|---|
| `assets/css/v3.css` | Primary cinematic site design system | Use as the base stylesheet; do not introduce a competing global theme |
| `assets/js/v3.js` | Shared Supabase client, header/footer, navigation, forms and content feeds | Reuse `window.__tnSupabaseClient`; extend its Community navigation menu |
| `assets/js/config.js` | Runtime Supabase configuration | Keep existing configuration mechanism |
| `tn_memberships` and `tn_is_staff()` | Free site accounts and staff authorization | Reuse for staff checks; do not overload site membership roles as partner roles |
| `tn_submissions` | General community intake | Keep for general public tips, nominations and existing submission flows |
| `tn_content` | Published articles, events, spotlights, episodes and other editorial content | Use as the public editorial destination after partner submissions are approved |
| `control-room/community/index.html` + `community-desk.js` | Private staff Community Desk | Extend with partner operations rather than creating a second staff inbox |
| `events/`, `newsroom/`, `the-253/spotlight/`, `the-253/story-map/` | Existing public community destinations | Connect partner events, stories and approved public locations to these experiences |
| `tn_production_episodes` and `tn_production_research` | Existing production planning foundation | Use for approved editorial-to-production handoffs |
| `tn_notifications` | Existing member notification inbox | Reuse for in-app partner notifications, with narrowly scoped additive fields/policies if required |
| `scripts/qa-public-pages.mjs` and Playwright tests | Existing static and browser QA | Extend both to cover the new public and private routes |

The target branch is a static HTML/CSS/JavaScript GitHub Pages site. Privileged operations must run through Supabase Edge Functions or another trusted backend. Never place a service-role/secret key in browser JavaScript.

## 3. Information architecture and routes

Add the following route family, using the existing directory-style static page pattern, `data-root`, `#site-header`, `#site-footer`, `main#main`, and `v3.css`.

### Public pages

- `community-partners/index.html` — landing page, featured partner, directory search and category filters.
- `community-partners/profile/index.html` — organization profile resolved by a safe slug query parameter.
- `community-partners/stories/index.html` — approved partner stories and features.
- `community-partners/events/index.html` — approved partner events, with links into the existing events experience.
- `community-partners/opportunities/index.html` — approved volunteer, donation and community-support opportunities.
- `community-partners/apply/index.html` — organization application and consent/verification disclosures.

### Authenticated organization pages

- `community-partners/portal/index.html` — partner dashboard and organization switcher where membership allows more than one organization.
- `community-partners/portal/profile/index.html` — public profile editor and preview.
- `community-partners/portal/media/index.html` — media uploads, approval state and replacement/removal requests.
- `community-partners/portal/submissions/index.html` — story, event and opportunity submissions with status history.
- `community-partners/portal/interviews/index.html` — interview and Community Spotlight requests.
- `community-partners/portal/team/index.html` — organization team and role management, manager-only.
- `community-partners/portal/notifications/index.html` — in-app notifications and read state.

### Staff operations

Extend `control-room/community/index.html` with a Community Partners workspace, or add a linked sub-route under `control-room/community/partners/` while retaining the existing Community Desk shell and authorization checks. Staff views: applications, organizations, profile/media moderation, submissions, events/opportunities, interview requests, partner invitations, notification history, and production handoffs.

### Navigation

Add a **Community Partners** entry to the existing `Community` dropdown in `assets/js/v3.js`. Keep existing links to The 253, Voice Wall, Spotlight, Story Map, Events, Newsroom and Submit a Story. Do not replace or rename those destinations; the partner program complements them.

## 4. Visual and interaction direction

- Follow V3's dark cinematic palette, raven/broadcast identity, gold accents, typography, spacing and responsive patterns.
- Use authentic Tacoma/Pierce County community photography, with image permissions and credits tracked.
- Keep directory cards editorial and accessible: organization name, category, short mission, service area, logo, and a clear profile link.
- Profile pages should prioritize mission, services, service areas, public contact methods, approved media, published stories and upcoming events.
- Partner portal and staff screens should be functional, restrained dashboards—not a second public-facing theme.
- Support keyboard navigation, visible focus, labels, status announcements, reduced motion, mobile layouts, empty/loading/error states and clear submission status.
- Never expose private applicant contact data, private uploads, internal notes or unapproved claims in public markup or API responses.

## 5. Data model — additive Supabase design

Before writing migrations, compare the live schema and policies with the migrations on the target branch. Do not assume the branch's SQL has all been applied to production. Keep all changes additive and preserve existing authentication, memberships, content, submissions, production and broadcast tables.

Recommended new tables:

| Table | Purpose | Important fields |
|---|---|---|
| `tn_partner_organizations` | Organization record and public identity | id, slug, name, category, mission, description, service_areas, website, public_contact, status, is_published, approved_at/by |
| `tn_partner_applications` | Private intake and review | organization fields, applicant contact, goals, consent, status, reviewer, internal notes |
| `tn_partner_members` | Organization-to-auth-user access | organization_id, user_id, role, invitation state, invited_by, joined_at |
| `tn_partner_invitations` | Auditable invitation lifecycle | organization_id, email, role, token/reference, invited_by, expires_at, accepted_at, revoked_at |
| `tn_partner_media` | Media metadata and moderation | organization_id, storage_path, media_type, alt_text, caption, status, submitted_by, approved_by |
| `tn_partner_submissions` | Partner story pitches and editorial requests | organization_id, submission_type, title, body, status, submitted_by, editorial notes |
| `tn_partner_events` | Structured event submissions and review | organization_id, title, starts_at, ends_at, venue/public location, public URL, status |
| `tn_partner_opportunities` | Volunteer, donation and support opportunities | organization_id, title, description, eligibility, deadline, contact route, status |
| `tn_partner_interview_requests` | Interview and broadcast requests | organization_id, proposed_topic, contact, availability, status, linked_episode_id |
| `tn_partner_audit_log` | Important access and editorial actions | actor, organization, action, entity, timestamp, safe metadata |

The names above are proposed names, not assertions that the tables already exist. Check for equivalent live tables before creating any.

### Reuse instead of duplication

- Approved articles, spotlights and events should be published into `tn_content` with the appropriate existing `content_type` and a stable organization reference in structured metadata or a dedicated nullable foreign key.
- Existing `tn_submissions` remains the general public intake path. Partner-only records need organization linkage, role-aware access and lifecycle tracking, so they belong in the dedicated partner submission/application tables.
- Partner notifications should integrate with `tn_notifications` where its current RLS and schema permit. Add a typed notification category and safe related-record reference only through an additive migration; do not repurpose production-only notification tables.
- Editorial handoff to production should create a record in the existing `tn_production_research` workflow, and optionally associate an existing `tn_production_episodes` record. Do not invent a parallel production assignment database.
- Do not copy private applicant emails/phones into public organization fields automatically.

## 6. Roles and authorization

Keep the site membership role and partner organization role separate.

**Site staff roles:** use the existing `tn_is_staff()` and current active `tn_memberships` rules for staff-only operations.

**Partner roles:**
- `manager`: edit the organization's public profile, manage its team, submit content, view organization activity.
- `editor`: edit profile content and manage submissions/media, but cannot change membership or ownership.
- `contributor`: submit stories, events and media, and view their own organization's records.
- Optional read-only `viewer` can be added later.

RLS requirements:
- Anonymous visitors can read only approved, published organization/profile/content fields.
- Applicants can submit applications but cannot read other applications or set their own approval state.
- Authenticated organization members can read only records belonging to organizations where they have an active membership.
- Only managers can invite/remove organization team members; invitations must be accepted by the invited authenticated identity.
- Only authorized Tacoma Nights staff can approve/decline applications, verify organizations, publish partner media/content, change publication state, and create production handoffs.
- Prevent client-side privilege escalation: role, organization_id, status, publication state, review metadata and ownership must be checked server-side and protected by RLS/constraints.
- Use column-level grants or trusted functions where needed to prevent partner members from changing identity, approval or moderation fields.
- Keep storage private. Upload paths must be scoped to the authenticated user's authorized organization. Public display uses a trusted media-approval process and expiring signed URLs or a controlled public-media delivery function.

## 7. Trusted backend functions

Implement and test Edge Functions before enabling their UI controls:

1. `tn-partner-invite` — staff-authorized invitation; validates approved organization, email and role; sends Supabase Auth invite; writes auditable invitation and membership state. Never accept arbitrary role or organization membership from an untrusted client.
2. `tn-partner-accept-invite` — validates the authenticated invited user and invitation state before activating membership.
3. `tn-partner-notify` — creates in-app notifications for the correct partner members; optional email delivery only after email provider, consent and unsubscribe handling are configured.
4. `tn-partner-public-media` — returns a short-lived signed URL only for media whose organization and asset are approved and published.
5. `tn-partner-submit` — optional server-side submission endpoint for CAPTCHA verification, rate limiting, validation and audit logging.
6. `tn-partner-publish` — staff-only editorial promotion into `tn_content`, with idempotency and audit logging.
7. `tn-partner-production-handoff` — staff-only conversion of an approved pitch into `tn_production_research`, optionally linked to an episode.

All functions must validate JWT identity and authorization, validate payloads, use least-privilege secrets, avoid leaking PII in logs, and return generic errors to unauthenticated users.

## 8. Key user workflows

### Organization application and approval
1. Applicant completes application and confirms authority to represent the organization.
2. Backend validates required fields, CAPTCHA/rate limits and duplicate applications.
3. Application is private and visible only to authorized staff.
4. Staff can request information, move to review, approve or decline, with an audit trail.
5. Approval creates/activates the organization record; it does not automatically create an organization membership.

### Invitation and account activation
1. Staff selects an approved organization, enters contact email and assigns the least-privilege role.
2. Trusted function sends an invitation through Supabase Auth and records pending state.
3. Invitee authenticates using the existing Tacoma Nights auth experience.
4. Acceptance function verifies the invitation email/user and activates the organization membership.
5. Portal access is derived from active membership, not a user-editable organization ID.

### Profile and media
1. Authorized partner role edits allowed public profile fields.
2. Logo, cover and gallery assets upload to a private organization-scoped bucket.
3. Media metadata is stored separately; all uploads begin pending review.
4. Staff approves or rejects each asset; public pages request a signed URL only for approved assets.
5. Replacing/removing a logo or cover retains moderation and audit history.

### Editorial submissions and publication
1. Partner submits a story, event or opportunity with supporting media.
2. Partner sees status and staff feedback, but cannot change review status.
3. Staff verifies claims, consent, event details and rights to submitted material.
4. Staff publishes into the existing `tn_content` system; public Community Partners pages and existing Newsroom/Events/Spotlight feeds can surface the published item.
5. Staff can hand a selected story to production, creating a linked `tn_production_research` item and, when scheduled, associating an episode.

### Notifications
- Notify the appropriate organization's active members when an invitation is accepted, profile/media is approved or rejected, a submission status changes, staff requests information, an interview is scheduled, or a story is published.
- In-app notifications are the initial release. Email notifications are a later opt-in integration and require verified sender, bounce/unsubscribe handling and consent.

## 9. Staff operations inside the existing Community Desk

Add a **Community Partners** workspace to the current staff Community Desk. Preserve its current staff authentication and role check.

Suggested views:
- Overview: applications awaiting review, approved partners, pending media, editorial submissions, events needing review, unread partner messages.
- Applications: search/filter, review details, request information, approve/decline, internal notes.
- Organizations: public profile preview, status, categories, service area, members and activity.
- Invitations: pending/accepted/expired/revoked state, resend and revoke.
- Editorial queue: stories, events, opportunities, interview requests and media moderation.
- Production handoff: create research item, select episode when appropriate, assign staff member and record the resulting production reference.
- Audit: who changed what and when.

## 10. Release plan and acceptance criteria

### Phase 0 — branch and schema verification
- Confirm target branch head and compare current schema, RLS, grants, buckets and Edge Functions.
- Document the migration order and rollback approach.
- Confirm which `tn_content`, `tn_notifications`, `tn_submissions` and production fields are already deployed.
- Acceptance: no duplicate tables or changed production/broadcast behavior; migration review approved before apply.

### Phase 1 — public Community Partners experience
- Add landing page, directory, profile template and nav link.
- Read only approved/published data; support search and category/service-area filters.
- Acceptance: useful empty states, responsive layout, accessible forms/links, no private fields in public queries.

### Phase 2 — applications and staff review
- Add private application table, public submission endpoint and Community Desk review UI.
- Add CAPTCHA and server-side rate limits before public promotion.
- Acceptance: anonymous users can insert only; no anonymous application reads; staff-only review; audit events for decisions.

### Phase 3 — invitations and partner access
- Add partner memberships, invitation table and trusted invite/accept functions.
- Build secure login and organization-scoped portal shell.
- Acceptance: invite-only onboarding; expired/revoked/used invitations fail; no self-enrollment or cross-organization reads.

### Phase 4 — profiles and media
- Add public profile editor, private storage upload, media metadata/moderation and signed media delivery.
- Acceptance: only allowed profile fields editable; only approved assets appear publicly; path ownership enforced by RLS/backend.

### Phase 5 — submissions, events and notifications
- Add partner story/event/opportunity/interview forms, submission history, in-app notifications and staff moderation.
- Publish approved items through `tn_content` so existing public feeds can reuse them.
- Acceptance: partner cannot publish directly; notification recipient scoping verified; existing general submission flows remain intact.

### Phase 6 — production integration and launch
- Add staff-controlled handoff into `tn_production_research` and optional episode association.
- Add operational dashboards, moderation guidance, partner terms, media release/consent, privacy and takedown process.
- Acceptance: no automatic broadcast scheduling; production staff retains editorial and scheduling control; end-to-end tests pass.

## 11. QA, observability and launch checklist

Extend `scripts/qa-public-pages.mjs` with every public and private static route, required title, `main#main`, V3 stylesheet/script, image alt and iframe title checks. Extend Playwright coverage for:
- desktop/tablet/mobile directory and profile rendering;
- public pages hide pending/unpublished organizations and media;
- application validation and success/error states;
- invitation acceptance, expiration and revocation;
- partner A cannot read or update partner B's data;
- manager/editor/contributor permission boundaries;
- upload MIME/size/path constraints and signed URL expiry;
- only staff can approve, publish, notify, or create production handoffs;
- existing membership, Community Desk, Events, Newsroom, The 253, production hub and broadcast routes remain functional.

Before launch:
- Review Supabase security advisor output and verify grants/policies directly.
- Confirm Edge Function secrets are configured securely.
- Configure CAPTCHA/rate limiting, privacy notice, partner terms, media permissions and takedown contact.
- Test account recovery and invitation resend/revoke.
- Verify public data API exposure is limited to the intended fields/tables.
- Run all static, browser, RLS and storage tests.
- Obtain editorial approval for the founding partner cohort.
- Deploy only after a reviewed PR and explicit release approval.

## 12. Non-goals for the first release

- Paid sponsorship tiers or paid listings.
- Automatic guaranteed television coverage.
- Automatic publishing from partner accounts.
- Public access to private media or applicant contact information.
- Replacing the existing Tacoma Nights membership/authentication system.
- Replacing the Community Desk, Newsroom, Events, The 253, production hub or broadcast systems.
- A separate CMS or a second production assignment engine.

## 13. Definition of done

Community Partners is ready for public launch when an organization can apply, be reviewed by staff, receive a secure invitation, activate its own scoped account, maintain its public profile, submit media and community content, track editorial status, and receive appropriate notifications—while Tacoma Nights staff retains verification, moderation, publication and production control. Public content must appear through the existing Tacoma Nights V3 design and editorial feeds, with no changes to the live production/broadcast stack.
