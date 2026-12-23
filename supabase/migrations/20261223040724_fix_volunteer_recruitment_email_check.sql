-- Correct the email-address validation pattern without backslash-escaping ambiguity.
alter table public.tn_volunteer_recruitment_requests
 drop constraint if exists tn_volunteer_recruitment_requests_contact_email_check;
alter table public.tn_volunteer_recruitment_requests
 add constraint tn_volunteer_recruitment_requests_contact_email_check
 check (contact_email ~* '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$');
