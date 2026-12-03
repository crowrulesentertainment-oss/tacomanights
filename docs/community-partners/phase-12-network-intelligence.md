# Tacoma Nights Community Partner Phase 12

Branch: `tacomanights-redesign`

Phase 12 adds network intelligence, regional impact reporting, initiative discovery, shared milestone progress, public community needs and annual impact reports.

## Public experiences

- `community-partners/impact/index.html`: regional impact snapshot, approved initiative stories, public community needs and annual reports.
- `community-partners/impact/story/index.html`: individual partner-approved initiative result page.
- Community Partners home links to the regional impact dashboard.

## Partner portal

The `Impact & needs` tab provides:
- Shared initiative milestone creation and status updates.
- Submission of initiative outcomes and public story copy for review.
- Per-organization approval controls for public sharing.
- Community need submissions with category, region, urgency and visibility.

Only active primary contacts and administrators can submit the relevant records. Public results require approval from both participating organizations before staff can publish them.

## Staff desk

`control-room/community/engagement/intelligence/index.html` provides:
- Collaboration performance totals across initiatives, tasks, milestones, events, campaign plans and messages.
- Review and publication of partner-submitted results, gated on two partner approvals.
- Review of community needs.
- Creation and publication of annual impact reports.

## Database

New tables:
- `tn_partner_initiative_milestones`
- `tn_partner_initiative_public_results`
- `tn_partner_community_needs`
- `tn_partner_annual_impact_reports`
- `tn_partner_initiative_public_result_approvals`

New views:
- `tn_partner_regional_impact_dashboard` — approved public outcomes only.
- `tn_partner_network_performance_dashboard` — security-invoker view using existing initiative-level RLS.

RLS is enabled on every new table. Anonymous access is limited to approved public result, public need, published report and aggregate dashboard reads. Anonymous users cannot read milestones or approval records, or insert/update any of these records. The public initiative story cannot be published until both participating organizations have approved the sharing record.

## Migrations

Applied migrations are recorded in Supabase and mirrored under `supabase/migrations/`:
- `20261203101536_tn_partner_network_intelligence_phase_12.sql`
- `20261203101554_tn_partner_network_intelligence_metrics_correction_phase_12.sql`
- `20261203101607_tn_partner_network_intelligence_public_column_grants_phase_12.sql`
- `20261203101630_tn_partner_network_intelligence_dashboard_view_fix_phase_12.sql`
- `20261203101724_tn_partner_network_public_filter_grants_phase_12.sql`
- `20261203102245_tn_partner_network_milestone_private_access_phase_12.sql`
- `20261203102612_tn_partner_network_metrics_decimal_validation_phase_12.sql`
- `20261203102725_tn_partner_network_performance_dashboard_phase_12.sql`
- `20261203102925_tn_partner_public_result_two_party_approval_phase_12.sql`

## Verification and remaining work

Verified:
- All five new tables have RLS enabled.
- Anonymous milestone and approval reads are denied.
- Anonymous inserts into approval, result, need and report tables are denied.
- Public regional impact view returns an aggregate row and is configured with `security_invoker=true`.
- Staff performance view returns aggregate collaboration counts and is configured with `security_invoker=true`.
- Decimal metric validation accepts decimal values and rejects negative values.
- No sample partner, result, need, approval or annual-report records were inserted.
- Supabase critical security findings returned by the advisor are pre-existing findings on unrelated views; none of the listed affected views is a Phase 12 view.

Not yet verified:
- Browser end-to-end flows with real partner and staff accounts.
- Two-organization approval in a real partner scenario.
- Live publication and public story rendering with real data.
- Production deployment.
- GitHub Actions checks: no workflow runs or status checks were returned for the checked commit.

No merge to `main` was performed.
