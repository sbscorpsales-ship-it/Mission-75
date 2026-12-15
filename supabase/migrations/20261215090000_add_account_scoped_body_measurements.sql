-- Account-scoped body measurements shared by Web, iOS and Android.
-- A member can save one cumulative measurement record per calendar date.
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
  updated_at timestamptz not null default now(),
  constraint body_measurements_user_day_unique unique (user_id, measured_on),
  constraint body_measurements_has_value check (
    weight_kg is not null or waist_cm is not null or neck_cm is not null or hip_cm is not null
  ),
  constraint body_measurements_weight_range check (weight_kg is null or weight_kg between 25 and 400),
  constraint body_measurements_waist_range check (waist_cm is null or waist_cm between 30 and 250),
  constraint body_measurements_neck_range check (neck_cm is null or neck_cm between 20 and 100),
  constraint body_measurements_hip_range check (hip_cm is null or hip_cm between 40 and 250)
);

create index if not exists body_measurements_user_measured_on_idx
  on public.body_measurements (user_id, measured_on desc);

alter table public.body_measurements enable row level security;

drop policy if exists body_measurements_select_own on public.body_measurements;
create policy body_measurements_select_own
  on public.body_measurements for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists body_measurements_insert_own on public.body_measurements;
create policy body_measurements_insert_own
  on public.body_measurements for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists body_measurements_update_own on public.body_measurements;
create policy body_measurements_update_own
  on public.body_measurements for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists body_measurements_delete_own on public.body_measurements;
create policy body_measurements_delete_own
  on public.body_measurements for delete to authenticated
  using ((select auth.uid()) = user_id);

grant select, insert, update, delete on public.body_measurements to authenticated;
revoke all on public.body_measurements from anon;

-- Merge only fields supplied by the member. Blank fields must not erase values
-- already recorded for that date. The owner is always derived from auth.uid().
create or replace function public.save_body_measurement(
  p_measured_on date,
  p_weight_kg numeric default null,
  p_waist_cm numeric default null,
  p_neck_cm numeric default null,
  p_hip_cm numeric default null
)
returns setof public.body_measurements
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  if p_measured_on is null or p_measured_on > current_date then
    raise exception 'Measurement date must be today or earlier' using errcode = '22007';
  end if;

  if p_weight_kg is null and p_waist_cm is null and p_neck_cm is null and p_hip_cm is null then
    raise exception 'At least one measurement is required' using errcode = '22023';
  end if;

  return query
  insert into public.body_measurements (
    user_id, measured_on, weight_kg, waist_cm, neck_cm, hip_cm, source
  ) values (
    auth.uid(), p_measured_on, p_weight_kg, p_waist_cm, p_neck_cm, p_hip_cm, 'manual'
  )
  on conflict (user_id, measured_on) do update
  set weight_kg = coalesce(excluded.weight_kg, public.body_measurements.weight_kg),
      waist_cm = coalesce(excluded.waist_cm, public.body_measurements.waist_cm),
      neck_cm = coalesce(excluded.neck_cm, public.body_measurements.neck_cm),
      hip_cm = coalesce(excluded.hip_cm, public.body_measurements.hip_cm),
      source = 'manual',
      updated_at = now()
  returning *;
end;
$$;

revoke all on function public.save_body_measurement(date, numeric, numeric, numeric, numeric) from public, anon;
grant execute on function public.save_body_measurement(date, numeric, numeric, numeric, numeric) to authenticated;

-- Ensure PostgREST discovers the newly-created table and RPC after migration.
notify pgrst, 'reload schema';
