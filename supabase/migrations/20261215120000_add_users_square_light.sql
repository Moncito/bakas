-- The profile square's light (prototype EditProfile: "Your square — pick
-- its light"). One of five; friends will see it next to the name (v1.1).
alter table public.users
  add column square_light text not null default 'amber'
  check (square_light in ('amber', 'coral', 'green', 'blue', 'violet'));

comment on column public.users.square_light is
  'The profile square''s color: amber, coral, green, blue or violet.';

-- Clients may edit it, like the other profile fields.
grant update (square_light) on public.users to authenticated;
