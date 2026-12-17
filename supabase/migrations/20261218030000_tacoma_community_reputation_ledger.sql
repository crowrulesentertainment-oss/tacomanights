-- Tacoma Nights Community 4.0: server-authoritative reputation ledger.
create table if not exists public.community_reputation_ledger (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 points integer not null check(points > 0 and points <= 20),
 reason text not null check(reason in ('published_post','published_comment')),
 source_type text not null check(source_type in ('post','comment')),
 source_id uuid not null,
 created_at timestamptz not null default now(),
 unique(source_type,source_id)
);
create index if not exists community_reputation_ledger_user_created_idx on public.community_reputation_ledger(user_id,created_at desc);
alter table public.community_reputation_ledger enable row level security;
drop policy if exists "Members read own reputation history" on public.community_reputation_ledger;
create policy "Members read own reputation history" on public.community_reputation_ledger for select to authenticated using(user_id=(select auth.uid()));
grant select on public.community_reputation_ledger to authenticated;
revoke insert,update,delete on public.community_reputation_ledger from anon,authenticated;
create or replace function public.community_award_reputation(p_user_id uuid,p_points integer,p_reason text,p_source_type text,p_source_id uuid)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare v_today integer; v_id uuid; v_achievement uuid;
begin
 if p_user_id is null or p_source_id is null or p_points not in(2,3) or p_source_type not in('post','comment') then return; end if;
 if (p_source_type='post' and p_reason<>'published_post') or (p_source_type='comment' and p_reason<>'published_comment') then return; end if;
 perform 1 from public.community_profiles where id=p_user_id; if not found then return; end if;
 select coalesce(sum(points),0) into v_today from public.community_reputation_ledger where user_id=p_user_id and created_at >= date_trunc('day',now() at time zone 'UTC') at time zone 'UTC';
 if v_today+p_points>20 then return; end if;
 insert into public.community_reputation_ledger(user_id,points,reason,source_type,source_id) values(p_user_id,p_points,p_reason,p_source_type,p_source_id) on conflict(source_type,source_id) do nothing returning id into v_id;
 if v_id is null then return; end if;
 update public.community_profiles set reputation=greatest(0,coalesce(reputation,0)+p_points),updated_at=now() where id=p_user_id;
 if p_source_type='post' then
  select id into v_achievement from public.community_achievements where code='first-post' limit 1;
  if v_achievement is not null then insert into public.community_member_achievements(user_id,achievement_id) values(p_user_id,v_achievement) on conflict do nothing; end if;
 end if;
end; $$;
revoke all on function public.community_award_reputation(uuid,integer,text,text,uuid) from public,anon,authenticated;
create or replace function public.community_on_published_post_reputation() returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
begin if new.is_published is true and new.status='published' then perform public.community_award_reputation(new.author_id,3,'published_post','post',new.id); end if; return new; end; $$;
create or replace function public.community_on_published_comment_reputation() returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
begin if new.status='published' then perform public.community_award_reputation(new.author_id,2,'published_comment','comment',new.id); end if; return new; end; $$;
drop trigger if exists community_posts_reputation_award on public.community_posts;
create trigger community_posts_reputation_award after insert on public.community_posts for each row execute function public.community_on_published_post_reputation();
drop trigger if exists community_comments_reputation_award on public.community_comments;
create trigger community_comments_reputation_award after insert on public.community_comments for each row execute function public.community_on_published_comment_reputation();
