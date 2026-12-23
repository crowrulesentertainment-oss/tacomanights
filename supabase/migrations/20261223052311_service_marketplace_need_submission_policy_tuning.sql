-- Keep anonymous and authenticated read paths separate and index organization/reviewer foreign keys.
drop policy if exists marketplace_need_submissions_public_read on public.marketplace_need_submissions;
drop policy if exists marketplace_need_submissions_owner_read on public.marketplace_need_submissions;
create policy marketplace_need_submissions_public_read
  on public.marketplace_need_submissions for select to anon
  using (status='published');
create policy marketplace_need_submissions_member_read
  on public.marketplace_need_submissions for select to authenticated
  using (status='published' or submitted_by=(select auth.uid()) or (select tn_is_admin()));
create index if not exists marketplace_need_submissions_organization_idx
  on public.marketplace_need_submissions(organization_id);
create index if not exists marketplace_need_submissions_reviewed_by_idx
  on public.marketplace_need_submissions(reviewed_by);