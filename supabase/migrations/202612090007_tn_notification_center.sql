-- Tacoma Nights Notification & Alert Center
-- Review and apply after migrations 001–006. No email/push delivery is implied.

alter table public.tn_notifications
  add column if not exists category text not null default 'system'
    check (category in ('assignment','session','approval','message','announcement','deadline','system')),
  add column if not exists priority text not null default 'normal'
    check (priority in ('low','normal','high','urgent')),
  add column if not exists source_type text,
  add column if not exists source_id uuid,
  add column if not exists expires_at timestamptz;

create index if not exists tn_notifications_unread_idx
  on public.tn_notifications(user_id, created_at desc) where read_at is null;
create index if not exists tn_notifications_category_idx
  on public.tn_notifications(user_id, category, created_at desc);

create table if not exists public.tn_notification_preferences (
  user_id uuid primary key references auth.users(id) on delete cascade,
  categories jsonb not null default
    '{"assignment":true,"session":true,"approval":true,"message":true,"announcement":true,"deadline":true,"system":true}'::jsonb,
  quiet_hours_enabled boolean not null default false,
  quiet_hours_start time,
  quiet_hours_end time,
  updated_at timestamptz not null default now(),
  check (
    (quiet_hours_enabled = false)
    or (quiet_hours_start is not null and quiet_hours_end is not null)
  )
);

alter table public.tn_notification_preferences enable row level security;
drop policy if exists tn_notification_preferences_self_read on public.tn_notification_preferences;
create policy tn_notification_preferences_self_read on public.tn_notification_preferences
for select to authenticated using (user_id = auth.uid());
drop policy if exists tn_notification_preferences_self_insert on public.tn_notification_preferences;
create policy tn_notification_preferences_self_insert on public.tn_notification_preferences
for insert to authenticated with check (user_id = auth.uid());
drop policy if exists tn_notification_preferences_self_update on public.tn_notification_preferences;
create policy tn_notification_preferences_self_update on public.tn_notification_preferences
for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
grant select, insert, update on public.tn_notification_preferences to authenticated;

create or replace function public.tn_emit_notification(
  p_user_id uuid,
  p_title text,
  p_body text,
  p_href text,
  p_category text,
  p_priority text default 'normal',
  p_source_type text default null,
  p_source_id uuid default null
)
returns void language plpgsql security definer
set search_path = public, auth
set row_security = off
as $fn$
declare v_enabled boolean;
begin
  if p_user_id is null or p_title is null or length(trim(p_title)) = 0 then return; end if;
  if p_category not in ('assignment','session','approval','message','announcement','deadline','system') then
    raise exception 'Unsupported notification category';
  end if;
  if p_href is not null and not (p_href like '/%' and p_href not like '//%') then
    p_href := null;
  end if;
  select case when jsonb_typeof(categories -> p_category) = 'boolean'
      then (categories ->> p_category)::boolean else true end
    into v_enabled from public.tn_notification_preferences where user_id = p_user_id;
  if coalesce(v_enabled, true) = false then return; end if;
  insert into public.tn_notifications(user_id,title,body,href,category,priority,source_type,source_id)
  values (p_user_id,left(trim(p_title),180),left(coalesce(p_body,''),2000),p_href,
    p_category,coalesce(p_priority,'normal'),p_source_type,p_source_id);
end;
$fn$;

-- Assignment alerts are sent to the newly assigned contributor, not the whole team.
create or replace function public.tn_notify_task_assignment()
returns trigger language plpgsql security definer
set search_path = public, auth
set row_security = off
as $fn$
declare v_episode text;
begin
  if new.assigned_to is not null and
     (tg_op = 'INSERT' or old.assigned_to is distinct from new.assigned_to) then
    select e.title into v_episode
    from public.tn_productions p join public.tn_episodes e on e.id = p.episode_id
    where p.id = new.production_id;
    perform public.tn_emit_notification(
      (select user_id from public.tn_team_members where id = new.assigned_to and status = 'active'),
      'New production assignment',
      new.title || case when v_episode is not null then ' · ' || v_episode else '' end,
      '/studio/contributor-home.html','assignment',
      case when new.priority in ('high','urgent') then new.priority else 'normal' end,
      'task',new.id
    );
  elsif new.assigned_to is not null and tg_op = 'UPDATE'
        and old.due_at is distinct from new.due_at then
    perform public.tn_emit_notification(
      (select user_id from public.tn_team_members where id = new.assigned_to and status = 'active'),
      'Task deadline updated',new.title || ' · ' || coalesce(to_char(new.due_at,'Mon DD, YYYY HH12:MI AM'),'Deadline removed'),
      '/studio/contributor-home.html','deadline','high','task',new.id
    );
  elsif new.assigned_to is not null and tg_op = 'UPDATE'
        and old.priority is distinct from new.priority then
    perform public.tn_emit_notification(
      (select user_id from public.tn_team_members where id = new.assigned_to and status = 'active'),
      'Task priority updated',new.title || ' · ' || new.priority || ' priority',
      '/studio/contributor-home.html','assignment',
      case when new.priority in ('high','urgent') then new.priority else 'normal' end,
      'task',new.id
    );
  end if;
  return new;
end;
$fn$;
drop trigger if exists tn_task_assignment_notification on public.tn_production_tasks;
create trigger tn_task_assignment_notification
after insert or update of assigned_to, due_at, priority on public.tn_production_tasks
for each row execute function public.tn_notify_task_assignment();

-- Recording invitations and schedule changes notify the linked team member.
create or replace function public.tn_notify_session_participant()
returns trigger language plpgsql security definer
set search_path = public, auth
set row_security = off
as $fn$
declare v_user uuid; v_title text; v_start timestamptz;
begin
  if new.team_member_id is null then return new; end if;
  select user_id into v_user from public.tn_team_members
    where id = new.team_member_id and status = 'active';
  select title,starts_at into v_title,v_start from public.tn_recording_sessions
    where id = new.session_id;
  perform public.tn_emit_notification(
    v_user,
    case when tg_op = 'INSERT' then 'Recording session invitation' else 'Recording participation updated' end,
    coalesce(v_title,'Recording session') || ' · ' || coalesce(to_char(v_start,'Mon DD, YYYY HH12:MI AM'),'time to be confirmed'),
    '/studio/contributor-home.html','session','high','recording_session',new.session_id
  );
  return new;
end;
$fn$;
drop trigger if exists tn_session_participant_notification on public.tn_recording_session_participants;
create trigger tn_session_participant_notification
after insert or update of attendance_status,session_id on public.tn_recording_session_participants
for each row execute function public.tn_notify_session_participant();

-- Session time/status changes notify every linked active team participant.
create or replace function public.tn_notify_session_schedule_change()
returns trigger language plpgsql security definer
set search_path = public, auth
set row_security = off
as $fn$
declare v_member record;
begin
  for v_member in
    select tm.user_id, rsp.team_member_id
    from public.tn_recording_session_participants rsp
    join public.tn_team_members tm on tm.id = rsp.team_member_id
    where rsp.session_id = new.id and tm.status = 'active'
  loop
    perform public.tn_emit_notification(
      v_member.user_id,'Recording schedule updated',
      new.title || ' · ' || to_char(new.starts_at,'Mon DD, YYYY HH12:MI AM') || ' · ' || replace(new.status,'_',' '),
      '/studio/contributor-home.html','session','high','recording_session',new.id
    );
  end loop;
  return new;
end;
$fn$;
drop trigger if exists tn_session_schedule_notification on public.tn_recording_sessions;
create trigger tn_session_schedule_notification
after update of starts_at,status on public.tn_recording_sessions
for each row when (old.starts_at is distinct from new.starts_at or old.status is distinct from new.status)
execute function public.tn_notify_session_schedule_change();

-- Approval requests go to the assigned reviewer.
create or replace function public.tn_notify_approval()
returns trigger language plpgsql security definer
set search_path = public, auth
set row_security = off
as $fn$
declare v_user uuid; v_episode text;
begin
  select title into v_episode from public.tn_episodes where id = new.episode_id;
  if tg_op = 'INSERT' or old.reviewer_id is distinct from new.reviewer_id then
    if new.reviewer_id is not null then
      select user_id into v_user from public.tn_team_members
        where id = new.reviewer_id and status = 'active';
      perform public.tn_emit_notification(
        v_user,'Approval requested',
        coalesce(v_episode,'Episode') || ' · ' || replace(new.approval_type,'_',' '),
        '/studio/episode.html','approval','high','approval',new.id
      );
    end if;
  end if;
  if tg_op = 'UPDATE' and old.status is distinct from new.status and new.requested_by is not null then
    perform public.tn_emit_notification(
      new.requested_by,'Approval status updated',
      coalesce(v_episode,'Episode') || ' · ' || replace(new.status,'_',' '),
      '/studio/episode.html','approval','normal','approval',new.id
    );
  end if;
  return new;
end;
$fn$;
drop trigger if exists tn_approval_notification on public.tn_approvals;
create trigger tn_approval_notification
after insert or update of reviewer_id, status on public.tn_approvals
for each row execute function public.tn_notify_approval();

-- A new message notifies the other participants in that private thread.
create or replace function public.tn_notify_conversation_message()
returns trigger language plpgsql security definer
set search_path = public, auth
set row_security = off
as $fn$
declare v_title text;
begin
  select title into v_title from public.tn_conversations where id = new.conversation_id;
  perform public.tn_emit_notification(
    tm.user_id,'New message: ' || coalesce(v_title,'Conversation'),
    left(new.body,220),'/studio/communication-center.html','message','normal',
    'message',new.id
  )
  from public.tn_conversation_members cm
  join public.tn_team_members tm on tm.id = cm.team_member_id
  where cm.conversation_id = new.conversation_id
    and tm.status = 'active'
    and tm.user_id <> (select user_id from public.tn_team_members where id = new.sender_team_member_id);
  return new;
end;
$fn$;
drop trigger if exists tn_message_notification on public.tn_messages;
create trigger tn_message_notification after insert on public.tn_messages
for each row execute function public.tn_notify_conversation_message();

-- Coordinators can publish an in-app announcement to all active members or selected roles.
create or replace function public.tn_publish_announcement(
  p_title text,
  p_body text,
  p_roles text[] default null,
  p_href text default '/studio/notifications.html',
  p_priority text default 'normal'
)
returns integer language plpgsql security definer
set search_path = public, auth
set row_security = off
as $fn$
declare v_count integer := 0; v_member record;
begin
  if not public.tn_has_role(array[
    'network_admin','executive_director','managing_producer','show_producer','community_manager'
  ]) then
    raise exception 'Not authorized to publish network announcements';
  end if;
  if p_title is null or length(trim(p_title)) = 0 or length(p_title) > 180 then
    raise exception 'Announcement title must be 1–180 characters';
  end if;
  if p_body is null or length(trim(p_body)) = 0 or length(p_body) > 2000 then
    raise exception 'Announcement body must be 1–2000 characters';
  end if;
  if p_roles is not null and exists (
    select 1 from unnest(p_roles) role_name
    where role_name not in (
      'network_admin','executive_director','managing_producer','show_producer',
      'host','editor','editorial_reviewer','broadcast_operator','community_manager',
      'community_moderator','partnership_manager','awards_coordinator','analyst'
    )
  ) then raise exception 'Invalid target role'; end if;
  for v_member in
    select user_id from public.tn_team_members
    where status = 'active' and (p_roles is null or role = any(p_roles))
  loop
    perform public.tn_emit_notification(v_member.user_id,p_title,p_body,p_href,
      'announcement',p_priority,'announcement',null);
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$fn$;

revoke all on function public.tn_emit_notification(uuid,text,text,text,text,text,text,uuid) from public, anon, authenticated;
revoke all on function public.tn_notify_task_assignment() from public, anon, authenticated;
revoke all on function public.tn_notify_session_participant() from public, anon, authenticated;
revoke all on function public.tn_notify_session_schedule_change() from public, anon, authenticated;
revoke all on function public.tn_notify_approval() from public, anon, authenticated;
revoke all on function public.tn_notify_conversation_message() from public, anon, authenticated;
revoke all on function public.tn_publish_announcement(text,text,text[],text,text) from public, anon;
grant execute on function public.tn_publish_announcement(text,text,text[],text,text) to authenticated;
-- No scheduled database job is installed by this migration. Deadline reminders
-- require a separately configured scheduler; this center can display those alerts
-- when generated by an approved scheduled workflow.
