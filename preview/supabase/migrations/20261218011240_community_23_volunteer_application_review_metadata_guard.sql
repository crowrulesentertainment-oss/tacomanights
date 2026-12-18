create or replace function public.tn_partner_protect_volunteer_application_identity()
returns trigger language plpgsql set search_path=public,pg_temp as $$
begin
 if tg_op='UPDATE' and (new.opportunity_id is distinct from old.opportunity_id or new.volunteer_user_id is distinct from old.volunteer_user_id) then
   raise exception 'Volunteer application identity cannot be changed';
 end if;
 if not public.tn_is_staff() then
   if new.status='withdrawn' and (new.reviewed_by is not null or new.reviewed_at is not null) then raise exception 'Withdrawn applications cannot carry review metadata'; end if;
   if new.status='applied' and (new.reviewed_by is not null or new.reviewed_at is not null) then raise exception 'New applications cannot carry review metadata'; end if;
   if new.status in ('accepted','declined') and (new.reviewed_by is distinct from auth.uid() or new.reviewed_at is null) then raise exception 'Application decisions must be recorded by the reviewing partner'; end if;
 end if;
 return new;
end $$;