alter table public.tn_partner_episode_segments alter column editorial_id drop not null;
alter table public.tn_partner_episode_segments add column if not exists broadcast_request_id uuid references public.tn_partner_broadcast_requests(id) on delete cascade;
alter table public.tn_partner_episode_segments drop constraint if exists tn_partner_episode_segments_source_check;
alter table public.tn_partner_episode_segments add constraint tn_partner_episode_segments_source_check check (editorial_id is not null or broadcast_request_id is not null);
create unique index if not exists tn_partner_episode_segments_broadcast_request_episode_uidx on public.tn_partner_episode_segments(broadcast_request_id,production_episode_id) where broadcast_request_id is not null;
