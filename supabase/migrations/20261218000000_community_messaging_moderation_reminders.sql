-- Tacoma Nights community messaging, notifications, moderation and event reminders.
-- Messaging/notification tables and reminder columns already exist; this migration
-- wires message notifications, admin report updates, realtime, and scheduled reminders.

create or replace function private.notify_community_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.community_notifications(user_id, actor_id, kind, message, target_url)
  values (
    new.recipient_id,
    new.sender_id,
    'new_message',
    'You received a new private message.',
    '/tacomanights/community.html?tab=messages'
  );
  return new;
end;
$$;

revoke all on function private.notify_community_message() from public, anon, authenticated;

drop trigger if exists community_message_notification on public.community_messages;
create trigger community_message_notification
after insert on public.community_messages
for each row execute function private.notify_community_message();

drop policy if exists "Platform admins can update community reports" on public.community_reports;
create policy "Platform admins can update community reports"
on public.community_reports
for update
to authenticated
using (public.crowrules_is_admin())
with check (
  public.crowrules_is_admin()
  and status in ('open', 'reviewing', 'resolved', 'dismissed')
);


-- Give platform administrators a narrowly scoped moderation path for reported
-- posts and comments, including hidden content that is no longer publicly readable.
drop policy if exists "Platform admins can read all community posts" on public.community_posts;
create policy "Platform admins can read all community posts"
on public.community_posts for select to authenticated
using (public.crowrules_is_admin());

drop policy if exists "Platform admins can moderate community posts" on public.community_posts;
create policy "Platform admins can moderate community posts"
on public.community_posts for update to authenticated
using (public.crowrules_is_admin())
with check (public.crowrules_is_admin() and status in ('published', 'hidden', 'removed'));

drop policy if exists "Platform admins can read all community comments" on public.community_comments;
create policy "Platform admins can read all community comments"
on public.community_comments for select to authenticated
using (public.crowrules_is_admin());

drop policy if exists "Platform admins can moderate community comments" on public.community_comments;
create policy "Platform admins can moderate community comments"
on public.community_comments for update to authenticated
using (public.crowrules_is_admin())
with check (public.crowrules_is_admin() and status in ('published', 'hidden', 'removed'));

create or replace function private.send_community_event_reminders()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  r record;
  v_count integer := 0;
begin
  for r in
    select rsvp.event_id, rsvp.user_id, e.title, e.starts_at
    from public.community_event_rsvps rsvp
    join public.community_events e on e.id = rsvp.event_id
    where rsvp.reminders_enabled = true
      and rsvp.reminder_sent_at is null
      and rsvp.response in ('going', 'interested')
      and e.status = 'published'
      and e.is_published = true
      and e.starts_at > now() + interval '23 hours'
      and e.starts_at <= now() + interval '24 hours'
    for update of rsvp skip locked
  loop
    insert into public.community_notifications(user_id, actor_id, kind, message, target_url)
    values (
      r.user_id,
      null,
      'event_reminder',
      'Reminder: ' || r.title || ' starts ' ||
        to_char(r.starts_at at time zone 'America/Los_Angeles', 'Dy, Mon FMDD at FMHH12:MI AM') || ' PT.',
      '/tacomanights/community.html?tab=events'
    );

    update public.community_event_rsvps
    set reminder_sent_at = now()
    where event_id = r.event_id
      and user_id = r.user_id
      and reminder_sent_at is null;

    v_count := v_count + 1;
  end loop;

  return v_count;
end;
$$;

revoke all on function private.send_community_event_reminders() from public, anon, authenticated;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'community_messages'
  ) then
    alter publication supabase_realtime add table public.community_messages;
  end if;
end;
$$;

do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(jobid)
    from cron.job
    where jobname = 'tacomanights-community-event-reminders';

    perform cron.schedule(
      'tacomanights-community-event-reminders',
      '*/5 * * * *',
      'select private.send_community_event_reminders();'
    );
  end if;
end;
$$;
