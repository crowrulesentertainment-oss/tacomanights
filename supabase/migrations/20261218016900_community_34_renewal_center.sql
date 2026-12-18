-- Community 34.0: renewal applications, refresher courses, history and scheduled reminders.
alter table public.cr_academy_courses_18 add column if not exists is_refresher boolean not null default false, add column if not exists refreshes_course_id uuid references public.cr_academy_courses_18(id) on delete set null;
create table if not exists public.cr_academy_renewal_applications_34(id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users(id) on delete cascade,certificate_id uuid not null references public.cr_academy_certificates_18(id),refresher_course_id uuid not null references public.cr_academy_courses_18(id),status text not null default 'in_progress' check(status in ('in_progress','ready_for_review','approved','denied','withdrawn')),applicant_note text not null default '',admin_note text not null default '',submitted_at timestamptz,reviewed_at timestamptz,reviewed_by uuid references auth.users(id),renewed_certificate_id uuid references public.cr_academy_certificates_18(id),created_at timestamptz not null default now(),updated_at timestamptz not null default now(),unique(user_id,certificate_id,refresher_course_id));
create index if not exists cr34_renewal_queue_idx on public.cr_academy_renewal_applications_34(status,submitted_at);
create table if not exists public.cr_academy_credential_history_34(id bigint generated always as identity primary key,certificate_id uuid not null references public.cr_academy_certificates_18(id) on delete cascade,user_id uuid not null references auth.users(id) on delete cascade,event_type text not null,actor_id uuid references auth.users(id),details jsonb not null default '{}'::jsonb,created_at timestamptz not null default now());
create index if not exists cr34_credential_history_idx on public.cr_academy_credential_history_34(certificate_id,created_at desc);
create table if not exists public.cr_academy_renewal_notifications_34(id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users(id) on delete cascade,certificate_id uuid not null references public.cr_academy_certificates_18(id) on delete cascade,reminder_type text not null check(reminder_type in ('60_day','30_day','7_day','expired')),title text not null,message text not null,read_at timestamptz,created_at timestamptz not null default now(),unique(certificate_id,reminder_type));
create table if not exists public.cr_academy_renewal_email_queue_34(id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users(id) on delete cascade,certificate_id uuid not null references public.cr_academy_certificates_18(id) on delete cascade,reminder_type text not null,status text not null default 'pending' check(status in ('pending','sent','failed','skipped')),attempts integer not null default 0,last_error text,sent_at timestamptz,created_at timestamptz not null default now(),unique(certificate_id,reminder_type));
alter table public.cr_academy_renewal_applications_34 enable row level security; alter table public.cr_academy_credential_history_34 enable row level security; alter table public.cr_academy_renewal_notifications_34 enable row level security; alter table public.cr_academy_renewal_email_queue_34 enable row level security;
drop policy if exists cr34_app_owner_select on public.cr_academy_renewal_applications_34; drop policy if exists cr34_app_owner_insert on public.cr_academy_renewal_applications_34; drop policy if exists cr34_app_owner_update on public.cr_academy_renewal_applications_34; drop policy if exists cr34_app_admin_all on public.cr_academy_renewal_applications_34; drop policy if exists cr34_history_owner_select on public.cr_academy_credential_history_34; drop policy if exists cr34_notification_owner_select on public.cr_academy_renewal_notifications_34; drop policy if exists cr34_notification_owner_update on public.cr_academy_renewal_notifications_34; drop policy if exists cr34_email_admin_select on public.cr_academy_renewal_email_queue_34;
create policy cr34_app_owner_select on public.cr_academy_renewal_applications_34 for select to authenticated using(user_id=(select auth.uid()));
create policy cr34_app_owner_insert on public.cr_academy_renewal_applications_34 for insert to authenticated with check(user_id=(select auth.uid()) and status='in_progress');
create policy cr34_app_owner_update on public.cr_academy_renewal_applications_34 for update to authenticated using(user_id=(select auth.uid()) and status in ('in_progress','denied')) with check(user_id=(select auth.uid()) and status in ('in_progress','withdrawn'));
create policy cr34_app_admin_all on public.cr_academy_renewal_applications_34 for all to authenticated using((select public.crowrules_is_admin())) with check((select public.crowrules_is_admin()));
create policy cr34_history_owner_select on public.cr_academy_credential_history_34 for select to authenticated using(user_id=(select auth.uid()) or (select public.crowrules_is_admin()));
create policy cr34_notification_owner_select on public.cr_academy_renewal_notifications_34 for select to authenticated using(user_id=(select auth.uid()));
create policy cr34_notification_owner_update on public.cr_academy_renewal_notifications_34 for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
create policy cr34_email_admin_select on public.cr_academy_renewal_email_queue_34 for select to authenticated using((select public.crowrules_is_admin()));
grant select,insert,update on public.cr_academy_renewal_applications_34 to authenticated; grant select on public.cr_academy_credential_history_34 to authenticated; grant select,update on public.cr_academy_renewal_notifications_34 to authenticated; grant select on public.cr_academy_renewal_email_queue_34 to authenticated;
create or replace function public.cr34_log_credential_event() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_op='INSERT' then insert into public.cr_academy_credential_history_34(certificate_id,user_id,event_type,actor_id,details) values(new.id,new.user_id,'issued',auth.uid(),jsonb_build_object('course_id',new.course_id,'verification_code',new.verification_code,'expires_at',new.expires_at)); return new; end if;
 if new.revoked_at is distinct from old.revoked_at and new.revoked_at is not null then insert into public.cr_academy_credential_history_34(certificate_id,user_id,event_type,actor_id,details) values(new.id,new.user_id,'revoked',coalesce(new.revoked_by,auth.uid()),jsonb_build_object('reason',new.revocation_reason)); end if;
 if new.expires_at is distinct from old.expires_at then insert into public.cr_academy_credential_history_34(certificate_id,user_id,event_type,actor_id,details) values(new.id,new.user_id,'expiry_changed',auth.uid(),jsonb_build_object('from',old.expires_at,'to',new.expires_at)); end if; return new;
end $$;
revoke all on function public.cr34_log_credential_event() from public,anon,authenticated;
drop trigger if exists cr34_history_insert on public.cr_academy_certificates_18; create trigger cr34_history_insert after insert on public.cr_academy_certificates_18 for each row execute function public.cr34_log_credential_event();
drop trigger if exists cr34_history_update on public.cr_academy_certificates_18; create trigger cr34_history_update after update on public.cr_academy_certificates_18 for each row execute function public.cr34_log_credential_event();
create or replace function public.cr34_submit_renewal_for_review(p_application_id uuid) returns void language plpgsql security definer set search_path='' as $$
declare a public.cr_academy_renewal_applications_34%rowtype; c public.cr_academy_courses_18%rowtype; n integer; ok boolean;
begin
 select * into a from public.cr_academy_renewal_applications_34 where id=p_application_id and user_id=auth.uid() for update;
 if not found or a.status not in ('in_progress','denied') then raise exception 'Renewal application unavailable'; end if;
 select * into c from public.cr_academy_courses_18 where id=a.refresher_course_id and status='published' and is_refresher=true; if not found then raise exception 'Refresher course unavailable'; end if;
 select count(*) into n from public.cr_academy_lessons_18 l where l.course_id=c.id and l.is_required and not exists(select 1 from public.cr_academy_lesson_progress_18 p where p.user_id=a.user_id and p.lesson_id=l.id and p.completed_at is not null); if n>0 then raise exception 'Complete all required refresher lessons first'; end if;
 if c.assessment_required then select coalesce((select x.passed from public.cr_academy_assessment_attempts_18 x where x.user_id=a.user_id and x.course_id=c.id order by x.submitted_at desc limit 1),false) into ok; if not ok then raise exception 'Pass the refresher assessment first'; end if; end if;
 update public.cr_academy_renewal_applications_34 set status='ready_for_review',submitted_at=now(),updated_at=now() where id=a.id;
end $$;
revoke all on function public.cr34_submit_renewal_for_review(uuid) from public,anon; grant execute on function public.cr34_submit_renewal_for_review(uuid) to authenticated;
create or replace function public.cr34_admin_review_renewal(p_application_id uuid,p_decision text,p_note text default '') returns uuid language plpgsql security definer set search_path='' as $$
declare a public.cr_academy_renewal_applications_34%rowtype; oldc public.cr_academy_certificates_18%rowtype; new_id uuid;
begin
 if auth.uid() is null or not (select public.crowrules_is_admin()) then raise exception 'Administrator access required'; end if;
 if p_decision not in ('approved','denied') then raise exception 'Invalid decision'; end if;
 select * into a from public.cr_academy_renewal_applications_34 where id=p_application_id for update; if not found or a.status<>'ready_for_review' then raise exception 'Application is not awaiting review'; end if;
 select * into oldc from public.cr_academy_certificates_18 where id=a.certificate_id and user_id=a.user_id;
 update public.cr_academy_renewal_applications_34 set status=p_decision,admin_note=left(coalesce(p_note,''),2000),reviewed_at=now(),reviewed_by=auth.uid(),updated_at=now() where id=a.id;
 if p_decision='approved' then insert into public.cr_academy_certificates_18(user_id,course_id,learner_name,is_public) values(a.user_id,a.refresher_course_id,oldc.learner_name,oldc.is_public) returning id into new_id; update public.cr_academy_renewal_applications_34 set renewed_certificate_id=new_id where id=a.id; insert into public.cr_academy_credential_history_34(certificate_id,user_id,event_type,actor_id,details) values(oldc.id,a.user_id,'renewed',auth.uid(),jsonb_build_object('new_certificate_id',new_id,'application_id',a.id)); end if; return new_id;
end $$;
revoke all on function public.cr34_admin_review_renewal(uuid,text,text) from public,anon; grant execute on function public.cr34_admin_review_renewal(uuid,text,text) to authenticated;
create or replace function public.cr34_schedule_renewal_reminders() returns integer language plpgsql security definer set search_path='' as $$
declare added integer:=0; r record; kind text;
begin
 for r in select id,user_id,expires_at from public.cr_academy_certificates_18 where revoked_at is null and expires_at is not null and expires_at::date in (current_date+60,current_date+30,current_date+7,current_date) loop
  kind:=case when r.expires_at::date=current_date then 'expired' when r.expires_at::date=current_date+7 then '7_day' when r.expires_at::date=current_date+30 then '30_day' else '60_day' end;
  insert into public.cr_academy_renewal_notifications_34(user_id,certificate_id,reminder_type,title,message) values(r.user_id,r.id,kind,case when kind='expired' then 'Volunteer credential expired' else 'Volunteer credential renewal reminder' end,'Your volunteer certificate expires on '||r.expires_at::date::text||'. Visit Volunteer Renewals to complete the refresher course and request renewal.') on conflict(certificate_id,reminder_type) do nothing;
  if found then added:=added+1; insert into public.cr_academy_renewal_email_queue_34(user_id,certificate_id,reminder_type) values(r.user_id,r.id,kind) on conflict(certificate_id,reminder_type) do nothing; end if;
 end loop; return added;
end $$;
revoke all on function public.cr34_schedule_renewal_reminders() from public,anon,authenticated;
select cron.unschedule(jobid) from cron.job where jobname='cr34-volunteer-renewal-reminders';
select cron.schedule('cr34-volunteer-renewal-reminders','0 17 * * *','select public.cr34_schedule_renewal_reminders();');


-- Tighten renewal review RPCs to SECURITY INVOKER. Completion is enforced by a transition trigger.
drop policy if exists cr34_renewal_admin_all on public.cr_academy_renewal_applications_34;
drop policy if exists cr34_renewal_owner_insert on public.cr_academy_renewal_applications_34;
drop policy if exists cr34_renewal_owner_select on public.cr_academy_renewal_applications_34;
drop policy if exists cr34_renewal_owner_update on public.cr_academy_renewal_applications_34;
drop policy if exists cr34_notifications_owner_select on public.cr_academy_renewal_notifications_34;
drop policy if exists cr34_notifications_owner_update on public.cr_academy_renewal_notifications_34;
drop policy if exists cr34_certificate_admin_insert on public.cr_academy_certificates_18;
create policy cr34_certificate_admin_insert on public.cr_academy_certificates_18 for insert to authenticated with check((select public.crowrules_is_admin()));
drop policy if exists cr34_app_owner_update on public.cr_academy_renewal_applications_34;
create policy cr34_app_owner_update on public.cr_academy_renewal_applications_34 for update to authenticated using(user_id=(select auth.uid()) and status in ('in_progress','denied')) with check(user_id=(select auth.uid()) and status in ('in_progress','denied','ready_for_review','withdrawn'));
create or replace function public.cr34_guard_renewal_transition() returns trigger language plpgsql set search_path='' as $$
declare c public.cr_academy_courses_18%rowtype; n integer; ok boolean;
begin
 if new.status='ready_for_review' and old.status in ('in_progress','denied') and not (select public.crowrules_is_admin()) then
  select * into c from public.cr_academy_courses_18 where id=new.refresher_course_id and status='published' and is_refresher=true;
  if not found then raise exception 'Refresher course unavailable'; end if;
  select count(*) into n from public.cr_academy_lessons_18 l where l.course_id=c.id and l.is_required and not exists(select 1 from public.cr_academy_lesson_progress_18 p where p.user_id=new.user_id and p.lesson_id=l.id and p.completed_at is not null);
  if n>0 then raise exception 'Complete all required refresher lessons first'; end if;
  if c.assessment_required then select coalesce((select x.passed from public.cr_academy_assessment_attempts_18 x where x.user_id=new.user_id and x.course_id=c.id order by x.submitted_at desc limit 1),false) into ok; if not ok then raise exception 'Pass the refresher assessment first'; end if; end if;
  new.submitted_at:=now();
 end if; return new;
end $$;
revoke all on function public.cr34_guard_renewal_transition() from public,anon,authenticated;
drop trigger if exists cr34_guard_renewal_transition on public.cr_academy_renewal_applications_34;
create trigger cr34_guard_renewal_transition before update on public.cr_academy_renewal_applications_34 for each row execute function public.cr34_guard_renewal_transition();
create or replace function public.cr34_submit_renewal_for_review(p_application_id uuid) returns void language plpgsql set search_path='' as $$
begin
 update public.cr_academy_renewal_applications_34 set status='ready_for_review',updated_at=now() where id=p_application_id and user_id=(select auth.uid()) and status in ('in_progress','denied');
 if not found then raise exception 'Renewal application unavailable'; end if;
end $$;
revoke all on function public.cr34_submit_renewal_for_review(uuid) from public,anon;
grant execute on function public.cr34_submit_renewal_for_review(uuid) to authenticated;
create or replace function public.cr34_admin_review_renewal(p_application_id uuid,p_decision text,p_note text default '') returns uuid language plpgsql set search_path='' as $$
declare a public.cr_academy_renewal_applications_34%rowtype; oldc public.cr_academy_certificates_18%rowtype; new_id uuid;
begin
 if auth.uid() is null or not (select public.crowrules_is_admin()) then raise exception 'Administrator access required'; end if;
 if p_decision not in ('approved','denied') then raise exception 'Invalid decision'; end if;
 select * into a from public.cr_academy_renewal_applications_34 where id=p_application_id for update;
 if not found or a.status<>'ready_for_review' then raise exception 'Application is not awaiting review'; end if;
 select * into oldc from public.cr_academy_certificates_18 where id=a.certificate_id and user_id=a.user_id;
 update public.cr_academy_renewal_applications_34 set status=p_decision,admin_note=left(coalesce(p_note,''),2000),reviewed_at=now(),reviewed_by=auth.uid(),updated_at=now() where id=a.id;
 if p_decision='approved' then
  insert into public.cr_academy_certificates_18(user_id,course_id,learner_name,is_public) values(a.user_id,a.refresher_course_id,oldc.learner_name,oldc.is_public) returning id into new_id;
  update public.cr_academy_renewal_applications_34 set renewed_certificate_id=new_id where id=a.id;
  insert into public.cr_academy_credential_history_34(certificate_id,user_id,event_type,actor_id,details) values(oldc.id,a.user_id,'renewed',auth.uid(),jsonb_build_object('new_certificate_id',new_id,'application_id',a.id));
 end if; return new_id;
end $$;
revoke all on function public.cr34_admin_review_renewal(uuid,text,text) from public,anon;
grant execute on function public.cr34_admin_review_renewal(uuid,text,text) to authenticated;

-- Private token used only by the scheduled email dispatcher.
create schema if not exists cr_internal;
create table if not exists cr_internal.cr34_worker_secrets(id boolean primary key default true check(id),token text not null);
alter table cr_internal.cr34_worker_secrets enable row level security;
revoke all on schema cr_internal from public,anon,authenticated;
revoke all on cr_internal.cr34_worker_secrets from public,anon,authenticated;
insert into cr_internal.cr34_worker_secrets(id,token) values(true,encode(gen_random_bytes(32),'hex')) on conflict(id) do nothing;
create or replace function public.cr34_validate_cron_token(p_token text) returns boolean language sql stable security definer set search_path='' as $$
 select p_token is not null and exists(select 1 from cr_internal.cr34_worker_secrets s where s.id=true and s.token=p_token)
$$;
revoke all on function public.cr34_validate_cron_token(text) from public,anon,authenticated;
grant execute on function public.cr34_validate_cron_token(text) to service_role;
create or replace function public.cr34_invoke_email_worker() returns void language plpgsql security definer set search_path='' as $$
declare token text;
begin
 select s.token into token from cr_internal.cr34_worker_secrets s where s.id=true;
 if token is null then raise exception 'Renewal worker token missing'; end if;
 perform net.http_post(url:='https://cevylpnoexugwgygvtgu.supabase.co/functions/v1/volunteer-renewal-email',headers:=jsonb_build_object('Content-Type','application/json','x-cron-secret',token),body:='{}'::jsonb);
end $$;
revoke all on function public.cr34_invoke_email_worker() from public,anon,authenticated;
select cron.unschedule(jobid) from cron.job where jobname='cr34-volunteer-renewal-email-worker';
select cron.schedule('cr34-volunteer-renewal-email-worker','10 17 * * *','select public.cr34_invoke_email_worker();');

create policy cr34_worker_secret_service_only on cr_internal.cr34_worker_secrets for select to service_role using(true);
