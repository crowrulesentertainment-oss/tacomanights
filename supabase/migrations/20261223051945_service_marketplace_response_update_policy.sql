-- Combine the responder withdrawal and need-owner decision rules into one update policy.
drop policy if exists regional_need_responses_owner_decide on public.regional_need_responses;
drop policy if exists regional_need_responses_member_withdraw on public.regional_need_responses;

create policy regional_need_responses_participant_update
  on public.regional_need_responses for update to authenticated
  using (
    (responder_id=(select auth.uid()) and status='submitted')
    or exists (
      select 1 from public.regional_needs n
      where n.id=need_id
        and (n.submitted_by=(select auth.uid()) or private.is_org_manager(n.organization_id))
    )
  )
  with check (
    (responder_id=(select auth.uid()) and status='withdrawn')
    or (
      status in ('accepted','declined')
      and exists (
        select 1 from public.regional_needs n
        where n.id=need_id
          and (n.submitted_by=(select auth.uid()) or private.is_org_manager(n.organization_id))
      )
    )
  );