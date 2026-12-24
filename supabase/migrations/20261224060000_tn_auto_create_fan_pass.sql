-- Automatically provision a personalized Digital Fan Pass for each Fan Pass signup.
begin;

create or replace function public.tn_create_fan_pass_for_signup()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  requested_name text;
begin
  if coalesce(new.raw_user_meta_data ->> 'tn_fan_pass_member', 'false') <> 'true' then
    return new;
  end if;

  requested_name := left(btrim(coalesce(new.raw_user_meta_data ->> 'display_name', '')), 60);
  if char_length(requested_name) < 2 then
    requested_name := 'Tacoma Fan';
  end if;

  insert into public.tn_fan_passes (user_id, display_name)
  values (new.id, requested_name)
  on conflict (user_id) do nothing;

  return new;
end;
$$;

revoke all on function public.tn_create_fan_pass_for_signup() from public, anon, authenticated;

drop trigger if exists tn_auth_user_create_fan_pass on auth.users;
create trigger tn_auth_user_create_fan_pass
after insert on auth.users
for each row
execute function public.tn_create_fan_pass_for_signup();

commit;
