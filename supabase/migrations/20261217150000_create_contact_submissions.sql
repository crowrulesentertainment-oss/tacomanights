-- Tacoma Nights contact form submissions.
-- Public visitors may submit messages; only trusted administrators should be granted
-- read/update access separately through an authenticated administrative workflow.
create table if not exists public.contact_submissions (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(btrim(name)) between 2 and 100),
  email text not null check (char_length(email) between 5 and 254),
  topic text not null check (topic in ('general','community','partnership','volunteering','programming','technical','press','other')),
  subject text not null check (char_length(btrim(subject)) between 3 and 160),
  message text not null check (char_length(btrim(message)) between 10 and 5000),
  created_at timestamptz not null default now(),
  status text not null default 'new' check (status in ('new','reviewing','responded','closed'))
);
alter table public.contact_submissions enable row level security;
revoke all on table public.contact_submissions from anon, authenticated;
grant insert on table public.contact_submissions to anon, authenticated;
drop policy if exists "Public can submit contact messages" on public.contact_submissions;
create policy "Public can submit contact messages"
on public.contact_submissions for insert to anon, authenticated
with check (
  char_length(btrim(name)) between 2 and 100
  and char_length(email) between 5 and 254
  and email ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,}$'
  and topic in ('general','community','partnership','volunteering','programming','technical','press','other')
  and char_length(btrim(subject)) between 3 and 160
  and char_length(btrim(message)) between 10 and 5000
  and status = 'new'
);
