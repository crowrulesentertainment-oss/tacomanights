update public.tn_partner_growth_preferences set digest_frequency='monthly' where digest_frequency='weekly';
alter table public.tn_partner_growth_preferences drop constraint if exists tn_partner_growth_preferences_digest_frequency_check;
alter table public.tn_partner_growth_preferences add constraint tn_partner_growth_preferences_digest_frequency_check check(digest_frequency in ('none','monthly'));
select cron.unschedule('tn-partner-growth-monthly-nudges');
select cron.schedule('tn-partner-growth-daily-outreach','0 17 * * *','select private.create_tn_partner_growth_nudges();');