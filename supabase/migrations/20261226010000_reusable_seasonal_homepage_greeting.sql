-- Tacoma Nights: reusable seasonal homepage greeting, managed in Mission Control.
-- Apply after the existing homepage content migration.
alter table public.tn_homepage_sections
  drop constraint if exists tn_homepage_sections_layout_check;
alter table public.tn_homepage_sections
  add constraint tn_homepage_sections_layout_check
  check (layout in ('standard','wide','cards','feature','banner','split','grid','holiday'));

insert into public.tn_homepage_sections
  (section_key,title,eyebrow,description,body,layout,sort_order,is_enabled)
values
  ('christmas-greeting',
   'Merry Christmas, Tacoma!',
   'A holiday message from the heart of the 253 · DECEMBER 24, 2026 · TACOMA, WASHINGTON',
   'May the lights shine a little brighter, the laughter last a little longer, and the people who matter most be close.',
   'To our neighbors across Tacoma, Pierce County and the South Sound — thank you for welcoming us into your community. To every viewer, creator, guest, volunteer, family and friend who has shared a story, offered encouragement or simply tuned in: you are part of what makes Tacoma Nights special.

However you celebrate, we hope this season brings you peace, comfort, renewed hope and a reminder that even the smallest acts of kindness can make a lasting difference. May the year ahead bring new stories to tell, new connections to make and more reasons to come together.

“One community. Many voices. A little more light for everyone.”

With gratitude and warmest wishes,
Your Tacoma Nights family

YOUR CITY · YOUR STORIES · YOUR WORLD.',
   'holiday',15,false)
on conflict (section_key) do nothing;
