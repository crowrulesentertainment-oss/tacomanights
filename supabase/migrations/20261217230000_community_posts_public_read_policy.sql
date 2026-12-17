-- Tacoma Nights community read policy.
-- Keep the public feed limited to posts explicitly marked published.
drop policy if exists "Public can read published community posts" on public.community_posts;
create policy "Public can read published community posts"
on public.community_posts
for select
to anon, authenticated
using (status = 'published' and is_published = true);
