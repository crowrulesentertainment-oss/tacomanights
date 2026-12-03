-- Tacoma Nights Phase 2.1 — Editorial automation and artwork storage
-- Applied to Supabase project cevylpnoexugwgygvtgu.
-- Reuses tn_content, tn_production_episodes, and tn_production_calendar.
-- Existing authentication and RLS policies remain in place.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('tacoma-nights-artwork','tacoma-nights-artwork',true,10485760,
  array['image/jpeg','image/png','image/webp','image/avif'])
on conflict (id) do nothing;

drop policy if exists "Tacoma Nights artwork public read" on storage.objects;
create policy "Tacoma Nights artwork public read"
on storage.objects for select to public
using (bucket_id = 'tacoma-nights-artwork');

drop policy if exists "Tacoma Nights staff upload artwork" on storage.objects;
create policy "Tacoma Nights staff upload artwork"
on storage.objects for insert to authenticated
with check (bucket_id = 'tacoma-nights-artwork' and public.tn_is_staff());

drop policy if exists "Tacoma Nights staff update artwork" on storage.objects;
create policy "Tacoma Nights staff update artwork"
on storage.objects for update to authenticated
using (bucket_id = 'tacoma-nights-artwork' and public.tn_is_staff())
with check (bucket_id = 'tacoma-nights-artwork' and public.tn_is_staff());

drop policy if exists "Tacoma Nights staff delete artwork" on storage.objects;
create policy "Tacoma Nights staff delete artwork"
on storage.objects for delete to authenticated
using (bucket_id = 'tacoma-nights-artwork' and public.tn_is_staff());

drop policy if exists "tn production episodes staff read" on public.tn_production_episodes;
create policy "tn production episodes staff read"
on public.tn_production_episodes for select to authenticated
using (public.tn_is_staff());

drop policy if exists "tn production calendar staff read" on public.tn_production_calendar;
create policy "tn production calendar staff read"
on public.tn_production_calendar for select to authenticated
using (public.tn_is_staff());

drop policy if exists "tn content production team read" on public.tn_content;
create policy "tn content production team read"
on public.tn_content for select to authenticated
using (private.tn_production_is_member());

create or replace function private.tn_publish_due_content()
returns integer
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_row record;
  v_published integer := 0;
  v_rows integer := 0;
begin
  for v_row in
    select c.id,
      case
        when pg_catalog.pg_input_is_valid(c.metadata ->> 'scheduled_publish_at', 'timestamp with time zone')
        then (c.metadata ->> 'scheduled_publish_at')::timestamptz
        else null
      end as publish_at
    from public.tn_content c
    where c.status = 'draft'
      and c.metadata ? 'scheduled_publish_at'
      and case
        when pg_catalog.pg_input_is_valid(c.metadata ->> 'scheduled_publish_at', 'timestamp with time zone')
        then (c.metadata ->> 'scheduled_publish_at')::timestamptz <= pg_catalog.now()
        else false
      end
    order by publish_at
    limit 100
  loop
    update public.tn_content
    set status = 'published',
        published_at = coalesce(published_at, v_row.publish_at),
        updated_at = pg_catalog.now()
    where id = v_row.id
      and status = 'draft';
    get diagnostics v_rows = row_count;
    v_published := v_published + v_rows;
  end loop;
  return v_published;
end;
$function$;

revoke all on function private.tn_publish_due_content() from public, anon, authenticated, service_role;
grant execute on function private.tn_publish_due_content() to postgres;

select cron.unschedule(jobid)
from cron.job
where jobname = 'tn-publish-scheduled-content';

select cron.schedule(
  'tn-publish-scheduled-content',
  '* * * * *',
  'select private.tn_publish_due_content();'
);
