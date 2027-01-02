-- Health Connect sport sessions can be genuine even when no step count exists.
-- Preserve NULL as "not supplied"; never invent zero steps for swimming, boxing, cycling, etc.
alter table public.activity_sessions
  alter column steps drop not null;
