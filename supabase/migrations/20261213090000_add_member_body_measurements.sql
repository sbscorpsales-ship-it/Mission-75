-- Historical member measurements for GATIVX body composition.
-- Intentionally not applied to the hosted Supabase project by this change.
create table if not exists public.body_measurements (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  measured_on date not null,
  weight_kg numeric(6,2),
  waist_cm numeric(6,2),
  neck_cm numeric(6,2),
  hip_cm numeric(6,2),
  source text not null default 'manual',
  created_at timestamptz not null default now(),
  constraint body_measurements_one_per_day unique (user_id, measured_on),
  constraint body_measurements_weight_range check (weight_kg is null or weight_kg between 25 and 400),
  constraint body_measurements_waist_range check (waist_cm is null or waist_cm between 30 and 250),
  constraint body_measurements_neck_range check (neck_cm is null or neck_cm between 20 and 100),
  constraint body_measurements_hip_range check (hip_cm is null or hip_cm between 40 and 250),
  constraint body_measurements_source_allowed check (source in ('manual','apple_health','health_connect'))
);

alter table public.body_measurements enable row level security;
revoke all on public.body_measurements from anon, authenticated;
grant select, insert, update on public.body_measurements to authenticated;

drop policy if exists body_measurements_select_own on public.body_measurements;
create policy body_measurements_select_own on public.body_measurements
  for select to authenticated using (user_id = (select auth.uid()));

drop policy if exists body_measurements_insert_own on public.body_measurements;
create policy body_measurements_insert_own on public.body_measurements
  for insert to authenticated with check (user_id = (select auth.uid()));

drop policy if exists body_measurements_update_own on public.body_measurements;
create policy body_measurements_update_own on public.body_measurements
  for update to authenticated using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

comment on table public.body_measurements is 'Historical member body measurements; RLS scopes every row to its authenticated member.';
comment on column public.body_measurements.weight_kg is 'Manually entered or platform-synced weight in kilograms.';
comment on column public.body_measurements.waist_cm is 'Circumference measured at the navel in centimetres.';
