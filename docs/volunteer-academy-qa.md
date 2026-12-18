# Volunteer Academy QA checklist

Status: static review completed in part; authenticated runtime verification is still pending.
Branch: `tacomanights-unified-platform`
Pull request: #83 (draft; do not merge or deploy as part of this checklist).

## Environment and safety

- [ ] Sign in with a real standard volunteer account.
- [ ] Sign in separately with a real moderator account.
- [ ] Confirm both accounts belong to the intended Supabase project.
- [ ] Use test records only; do not enter real volunteer personal data.
- [ ] Confirm the site uses the public Supabase anon key and never exposes a service-role key.
- [ ] Confirm sign-out returns the page to guest state.

## Moderator setup prerequisites

- [ ] Create a draft course in Course Studio.
- [ ] Add at least two lessons, including one preview lesson.
- [ ] Publish the course.
- [ ] Create one open leadership position.
- [ ] Create a second leadership position and leave it closed.
- [ ] Create or approve a mentor profile for a test account.

## Standard volunteer checks

- [ ] Guest can see published course previews but cannot enroll or access non-preview lessons.
- [ ] Volunteer can enroll in a published course.
- [ ] Volunteer can open enrolled lessons and mark each lesson complete.
- [ ] Volunteer cannot access draft courses or another volunteer's progress.
- [ ] Volunteer can see only their own certificates and renewal requests.
- [ ] Volunteer can submit a renewal request for their own active certificate.
- [ ] Volunteer can browse active mentors and submit a mentorship request.
- [ ] Volunteer can accept or decline only requests addressed to them as mentor.
- [ ] Volunteer can cancel only their own pending mentorship request.
- [ ] Volunteer can apply to open leadership positions.
- [ ] Volunteer cannot apply to closed positions.
- [ ] Volunteer can see only their own leadership applications.
- [ ] Volunteer can withdraw their own submitted or reviewing leadership application.
- [ ] Volunteer cannot change another person's application or moderator decisions.

## Moderator checks

- [ ] Moderator can create and publish courses and manage lessons.
- [ ] Moderator can see and review certificates, while issuance is rejected until enrollment and every lesson's progress are complete.
- [ ] Moderator can review renewal requests and approve or decline pending requests.
- [ ] Moderator can approve pending mentor profiles.
- [ ] Moderator can review mentorship activity permitted by the current policies.
- [ ] Moderator can create leadership positions and review applications.
- [ ] Moderator can mark an application reviewing, accept it, or decline it.
- [ ] Moderator actions persist after refresh and are reflected consistently for the volunteer.

## Negative and regression checks

- [ ] A volunteer cannot insert a certificate or approve their own certificate.
- [ ] A volunteer cannot publish or edit a course.
- [ ] A volunteer cannot approve their own mentor profile.
- [ ] A volunteer cannot read another volunteer's private application, progress, certificate, or renewal request.
- [ ] A volunteer cannot update another volunteer's mentorship or leadership request.
- [ ] Anonymous users cannot write Academy records.
- [ ] Retry/error states do not falsely claim that the database migration is missing.
- [ ] All six Academy pages load without uncaught console errors.

## Known limitations before sign-off

- The Academy tables were created with RLS enabled, but the tables currently contain no Academy records. Populate test data through the moderator UI before exercising learner workflows.
- No authenticated member or moderator browser session was available during static QA. None of the runtime checks above should be marked passed until performed in a real signed-in browser.
- Mentor profile self-edits after approval need a deliberate workflow: current self-service policy permits profile writes only while `is_active = false`. Do not weaken that policy to make editing appear to work.
- Existing project-wide SECURITY DEFINER advisor findings are outside the Academy v1 migration scope and require separate review.

## Sign-off

Record the date, tester role (not credentials), browser, test data IDs, pass/fail result, and sanitized error text for each executed test. Never put passwords, access tokens, service-role keys, or personal volunteer data in this document.

## Mentor profile change workflow

- [ ] New mentor applicant submits a profile change request; it remains pending and is not publicly listed.
- [ ] Approved mentor submits a profile edit; the active public profile remains unchanged while the request is pending.
- [ ] A member cannot read or modify another member's profile change request.
- [ ] A member cannot approve or decline their own request.
- [ ] Moderator approves a pending request; profile changes are applied and the mentor is active in the directory.
- [ ] Moderator declines a pending request; existing active profile remains unchanged.
- [ ] A member cannot submit a second pending request while one is already awaiting review.
- [ ] A member can submit a new request after the prior request is approved or declined.
