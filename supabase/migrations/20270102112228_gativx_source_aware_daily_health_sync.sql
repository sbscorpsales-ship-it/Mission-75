-- GATIVX source-aware daily health sync.
-- Preserve platform-specific aggregates separately; never add overlapping device totals.
create table if not exists public.daily_metric_sources (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  log_date date not null,
  metric_key text not null check (metric_key in ('steps', 'active_energy')),
  metric_value numeric(14,2) not null check (metric_value >= 0),
  unit text not null check (
    (metric_key = 'steps' and unit = 'count') or
    (metric_key = 'active_energy' and unit = 'kcal')
  ),
  source_platform text not null check (source_platform in ('apple_healthkit', 'health_connect')),
  source_device text not null default 'platform aggregate',
  source_updated_at timestamptz not null,
  synced_at timestamptz not null default now(),
  calculation_method text not null default 'platform_daily_aggregate',
  unique (user_id, log_date, metric_key, source_platform)
);

create index if not exists daily_metric_sources_user_date_idx
  on public.daily_metric_sources (user_id, log_date desc, metric_key);

alter table public.daily_metric_sources enable row level security;

drop policy if exists "Members read own daily metric sources" on public.daily_metric_sources;
create policy "Members read own daily metric sources"
  on public.daily_metric_sources for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Members insert own daily metric sources" on public.daily_metric_sources;
create policy "Members insert own daily metric sources"
  on public.daily_metric_sources for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Members update own daily metric sources" on public.daily_metric_sources;
create policy "Members update own daily metric sources"
  on public.daily_metric_sources for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

revoke all on public.daily_metric_sources from anon, public;
grant select, insert, update on public.daily_metric_sources to authenticated;

create or replace function public.sync_daily_metric_source(
  p_log_date date,
  p_metric_key text,
  p_metric_value numeric,
  p_unit text,
  p_source_platform text,
  p_source_device text default 'platform aggregate',
  p_source_updated_at timestamptz default now()
) returns void
language plpgsql
set search_path = public
as $function$
declare
  v_user_id uuid := auth.uid();
  v_legacy_source text;
  v_rows integer;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;
  if p_log_date is null or p_metric_key is null
     or p_metric_key not in ('steps', 'active_energy')
     or p_metric_value is null or p_metric_value < 0
     or p_unit is null
     or p_source_platform is null
     or p_source_platform not in ('apple_healthkit', 'health_connect')
     or p_source_updated_at is null then
    raise exception 'Invalid daily health metric payload';
  end if;
  if p_metric_key = 'steps' and (p_unit <> 'count' or p_metric_value > 1000000) then
    raise exception 'Invalid steps value or unit';
  end if;
  if p_metric_key = 'active_energy' and (p_unit <> 'kcal' or p_metric_value > 100000) then
    raise exception 'Invalid active energy value or unit';
  end if;

  v_legacy_source := case p_source_platform
    when 'apple_healthkit' then 'apple_health'
    when 'health_connect' then 'health_connect'
  end;

  insert into public.daily_metric_sources (
    user_id, log_date, metric_key, metric_value, unit,
    source_platform, source_device, source_updated_at, synced_at, calculation_method
  ) values (
    v_user_id, p_log_date, p_metric_key, p_metric_value, p_unit,
    p_source_platform, coalesce(nullif(p_source_device, ''), 'platform aggregate'),
    p_source_updated_at, now(), 'platform_daily_aggregate'
  )
  on conflict (user_id, log_date, metric_key, source_platform)
  do update set
    metric_value = excluded.metric_value,
    unit = excluded.unit,
    source_device = excluded.source_device,
    source_updated_at = excluded.source_updated_at,
    synced_at = now(),
    calculation_method = excluded.calculation_method
  where public.daily_metric_sources.source_updated_at <= excluded.source_updated_at;

  get diagnostics v_rows = row_count;
  if v_rows = 0 then
    return;
  end if;

  -- daily_logs remains the Web Hub's canonical daily summary. The first valid
  -- platform source owns the canonical field for that day; the same platform
  -- can refresh it. A second platform is retained in daily_metric_sources but
  -- never overwrites the canonical value or gets blindly added to it.
  if p_metric_key = 'steps' then
    insert into public.daily_logs (user_id, log_date, steps, steps_source, steps_updated_at)
    values (v_user_id, p_log_date, p_metric_value::integer, v_legacy_source, p_source_updated_at)
    on conflict (user_id, log_date) do update
      set steps = excluded.steps,
          steps_source = excluded.steps_source,
          steps_updated_at = excluded.steps_updated_at
      where public.daily_logs.steps is null
         or public.daily_logs.steps_source = v_legacy_source;
  else
    insert into public.daily_logs (
      user_id, log_date, active_energy_kcal, active_energy_source, active_energy_updated_at
    )
    values (v_user_id, p_log_date, round(p_metric_value)::integer, v_legacy_source, p_source_updated_at)
    on conflict (user_id, log_date) do update
      set active_energy_kcal = excluded.active_energy_kcal,
          active_energy_source = excluded.active_energy_source,
          active_energy_updated_at = excluded.active_energy_updated_at
      where public.daily_logs.active_energy_kcal is null
         or public.daily_logs.active_energy_source = v_legacy_source;
  end if;
end;
$function$;

revoke all on function public.sync_daily_metric_source(date,text,numeric,text,text,text,timestamptz) from public, anon;
grant execute on function public.sync_daily_metric_source(date,text,numeric,text,text,text,timestamptz) to authenticated;

-- Keep the existing iOS RPC contract while routing Apple Health data through
-- the source-aware ledger and protected canonical daily summary.
create or replace function public.sync_healthkit_daily_energy(
  p_log_date date,
  p_active_energy_kcal integer,
  p_updated_at timestamptz default now()
) returns void
language plpgsql
set search_path = public
as $function$
begin
  if p_log_date is null or p_active_energy_kcal is null or p_active_energy_kcal < 0 then
    raise exception 'A valid date and non-negative active energy value are required';
  end if;
  perform public.sync_daily_metric_source(
    p_log_date, 'active_energy', p_active_energy_kcal, 'kcal',
    'apple_healthkit', 'Apple Health', coalesce(p_updated_at, now())
  );
end;
$function$;

create or replace function public.sync_healthkit_daily_steps(
  p_log_date date,
  p_steps integer,
  p_updated_at timestamptz default now()
) returns void
language plpgsql
set search_path = public
as $function$
begin
  if p_log_date is null or p_steps is null or p_steps < 0 then
    raise exception 'A valid date and non-negative step count are required';
  end if;
  perform public.sync_daily_metric_source(
    p_log_date, 'steps', p_steps, 'count',
    'apple_healthkit', 'Apple Health', coalesce(p_updated_at, now())
  );
end;
$function$;

revoke all on function public.sync_healthkit_daily_energy(date,integer,timestamptz) from public, anon;
revoke all on function public.sync_healthkit_daily_steps(date,integer,timestamptz) from public, anon;
grant execute on function public.sync_healthkit_daily_energy(date,integer,timestamptz) to authenticated;
grant execute on function public.sync_healthkit_daily_steps(date,integer,timestamptz) to authenticated;
