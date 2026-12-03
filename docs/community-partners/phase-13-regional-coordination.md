# Tacoma Nights Community Partner Phase 13

Branch: tacomanights-redesign

Phase 13 extends the existing Phase 10 resource marketplace and Phase 12 community-needs system. It does not create a duplicate organization or resource directory.

## Partner experiences

The portal's **Funding & resource matches** tab provides:
- Browse currently published funding and sponsorship opportunities.
- Submit one funding-interest inquiry per organization and opportunity.
- View the organization's inquiry status and staff referral note.
- Match a published resource offer against a compatible published community need.
- Allow the requesting organization to accept or decline a proposed match.
- Allow the offering organization to withdraw a pending proposal or mark an accepted match fulfilled.

Volunteer assistance uses the existing volunteers resource category and availability field, so partner volunteer offers can be matched to published volunteer needs without a separate volunteer directory.

## Public funding directory

- community-partners/funding/index.html
- assets/js/community-partner-funding-public.js
- assets/css/community-partner-funding.css

The public directory displays only staff-published opportunities, with search, category filtering, funder information, eligibility, region, deadline, amount range and HTTPS source/application links.

## Staff coordination desk

The existing Network Intelligence Desk now includes:
- Funding opportunity creation and publication/closure.
- Funding-interest review and referral status.
- A cross-organization resource-match activity view.

Only staff can create, publish, close or archive funding opportunities and update funding-interest review status.

## Database

New tables:
- tn_partner_funding_opportunities
- tn_partner_funding_interests
- tn_partner_resource_matches

All three tables have RLS enabled. Anonymous access is limited to SELECT on published, non-expired funding opportunities. Anonymous users cannot read or write funding interests or resource matches.

Partner funding-interest submission requires an active primary contact or administrator membership and a currently published opportunity. Resource-match submission requires a published resource offer and a compatible published community need, with the proposing user an active primary contact or administrator of the offering organization.

The resource-match update trigger freezes the need, listing, organizations and proposer. It permits only the receiving organization to accept/decline, and only the offering organization to withdraw a pending proposal or mark an accepted match fulfilled. The trigger function is in the private schema, uses SECURITY INVOKER, has a fixed search path and is not directly executable by anon/authenticated.

Funding interests are coordination records only. They are not grant applications, guarantees of funding, payment instructions or money transfers.

## Migrations

Applied in Supabase and mirrored in supabase/migrations/:
- 20261203104059_tn_partner_regional_coordination_phase_13.sql
- 20261203104108_tn_partner_resource_match_transition_guard_phase_13.sql
- 20261203104322_tn_partner_coordination_least_privilege_grants_phase_13.sql
- 20261203104535_tn_partner_resource_match_public_need_scope_fix_phase_13.sql

## Verification and limitations

Verified:
- RLS is enabled on all three new tables.
- Anonymous SELECT is granted only for the funding opportunities table.
- Anonymous INSERT/UPDATE/DELETE on funding opportunities is denied.
- Anonymous SELECT/INSERT on funding interests and resource matches is denied.
- Authenticated roles have the required Data API grants; row access is constrained by RLS.
- The private resource-match guard function cannot be executed directly by anon or authenticated roles.
- New tables contain no test or sample records.
- JavaScript delimiter checks pass for the three Phase 13 scripts.
- Static QA coverage includes the public funding page, scripts, stylesheet and migrations.

Not yet verified:
- Real partner/staff browser end-to-end testing.
- Actual funding opportunity publishing and interest submission.
- Real two-organization resource match acceptance and fulfilment.
- Production deployment and GitHub Actions workflow execution.

The Supabase Security Advisor still reports nine critical SECURITY DEFINER view findings on pre-existing, unrelated views elsewhere in the project; none is one of the Phase 13 tables or views. No merge to main was performed.
