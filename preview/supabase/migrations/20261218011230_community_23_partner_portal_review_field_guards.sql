create or replace function public.tn_partner_protect_volunteer_application_identity()
returns trigger language plpgsql set search_path=public,pg_temp as $$
begin
 if tg_op='UPDATE' and (new.opportunity_id is distinct from old.opportunity_id or new.volunteer_user_id is distinct from old.volunteer_user_id) then
   raise exception 'Volunteer application identity cannot be changed';
 end if;
 if not public.tn_is_staff() then
   if new.reviewed_by is not null and new.reviewed_by is distinct from auth.uid() then raise exception 'Invalid volunteer review actor'; end if;
   if new.reviewed_at is not null and new.status not in ('accepted','declined') then raise exception 'Invalid volunteer review timestamp'; end if;
 end if;
 return new;
end $$;
drop trigger if exists tn_partner_protect_volunteer_application_identity on public.tn_partner_volunteer_applications;
create trigger tn_partner_protect_volunteer_application_identity
before insert or update on public.tn_partner_volunteer_applications
for each row execute function public.tn_partner_protect_volunteer_application_identity();

create or replace function public.tn_partner_protect_impact_metric_identity()
returns trigger language plpgsql set search_path=public,pg_temp as $$
begin
 if tg_op='UPDATE' and (new.organization_id is distinct from old.organization_id or new.reported_by is distinct from old.reported_by) then
   raise exception 'Impact metric ownership cannot be changed';
 end if;
 if not public.tn_is_staff() and (new.reviewed_by is not null or new.reviewed_at is not null or new.review_note is not null) then
   raise exception 'Only Tacoma Nights staff can set impact review fields';
 end if;
 return new;
end $$;
drop trigger if exists tn_partner_protect_impact_metric_identity on public.tn_partner_impact_metrics;
create trigger tn_partner_protect_impact_metric_identity
before insert or update on public.tn_partner_impact_metrics
for each row execute function public.tn_partner_protect_impact_metric_identity();