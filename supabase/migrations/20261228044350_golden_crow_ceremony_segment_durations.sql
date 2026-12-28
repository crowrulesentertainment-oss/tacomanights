alter table public.community_golden_crow_ceremony_schedule
 add column if not exists duration_minutes integer not null default 15;

alter table public.community_golden_crow_ceremony_schedule
 drop constraint if exists community_golden_crow_ceremony_schedule_duration_minutes_check;

alter table public.community_golden_crow_ceremony_schedule
 add constraint community_golden_crow_ceremony_schedule_duration_minutes_check
 check (duration_minutes between 1 and 240);
