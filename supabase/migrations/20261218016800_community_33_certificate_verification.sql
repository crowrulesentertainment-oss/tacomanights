-- Community 33.0: public credential verification, printable downloads, renewal notices and admin oversight.
alter table public.cr_academy_certificates_18
 add column if not exists verification_code text not null default ('CR-' || upper(substr(replace(gen_random_uuid()::text,'-',''),1,16))),
 add column if not exists revoked_at timestamptz,
 add column if not exists revoked_by uuid references auth.users(id),
 add column if not exists revocation_reason text,
 add column if not exists renewal_notice_ack_at timestamptz;
create unique index if not exists cr33_certificate_verification_code_uidx on public.cr_academy_certificates_18(verification_code);
create index if not exists cr33_certificate_expiry_idx on public.cr_academy_certificates_18(expires_at) where expires_at is not null and revoked_at is null;
alter table public.cr_academy_certificates_18 alter column is_public set default false;
revoke select on public.cr_academy_certificates_18 from anon, public;
grant select (verification_code,learner_name,course_id,issued_at,expires_at,is_public,revoked_at) on public.cr_academy_certificates_18 to anon;
grant select,insert,update on public.cr_academy_certificates_18 to authenticated;
drop policy if exists cr33_certificate_admin_read on public.cr_academy_certificates_18;
create policy cr33_certificate_admin_read on public.cr_academy_certificates_18 for select to authenticated using((select public.crowrules_is_admin()));
drop policy if exists cr33_certificate_owner_update on public.cr_academy_certificates_18;
create policy cr33_certificate_owner_update on public.cr_academy_certificates_18 for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
drop policy if exists cr33_certificate_admin_update on public.cr_academy_certificates_18;
create policy cr33_certificate_admin_update on public.cr_academy_certificates_18 for update to authenticated using((select public.crowrules_is_admin())) with check((select public.crowrules_is_admin()));
create or replace view public.cr_academy_public_certificate_verification_33 with(security_invoker=true) as
select verification_code,learner_name,course_id,issued_at,expires_at,
 case when revoked_at is not null then 'revoked' when expires_at is not null and expires_at<=now() then 'expired' else 'valid' end as credential_status
from public.cr_academy_certificates_18 where is_public=true;
grant select on public.cr_academy_public_certificate_verification_33 to anon,authenticated;
