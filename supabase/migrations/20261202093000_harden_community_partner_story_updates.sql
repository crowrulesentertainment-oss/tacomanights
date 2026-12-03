-- Keep partner story submissions immutable after submission until staff review.
-- The portal currently supports create/read; all editorial and production fields remain staff-controlled.
drop policy if exists "tn cp story member update draft" on public.tn_community_partner_stories;
