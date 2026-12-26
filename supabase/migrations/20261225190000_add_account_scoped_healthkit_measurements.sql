-- Account-scoped, idempotent storage for measured Apple Health samples.
-- This migration is source-only in this PR; it is not applied to production.
create table if not exists public.health_measurements (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references auth.users(id) on delete cascade,
    metric_key text not null check (metric_key in (
        'heart_rate','exercise_minutes','walking_running_distance','weight',
        'blood_pressure_systolic','blood_pressure_diastolic','oxygen_saturation',
        'heart_rate_variability_sdnn','respiratory_rate','body_temperature','sleep_stage'
    )),
    numeric_value numeric,
    text_value text,
    unit text not null,
    measured_at timestamptz not null,
    ended_at timestamptz not null,
    source text not null default 'apple_health',
    source_record_id text not null,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint health_measurements_valid_interval check (ended_at >= measured_at),
    constraint health_measurements_one_value check (
        (numeric_value is not null and text_value is null) or
        (numeric_value is null and text_value is not null)
    ),
    constraint health_measurements_source_record_unique unique (user_id, source, source_record_id)
);

create index if not exists health_measurements_user_metric_time_idx
    on public.health_measurements (user_id, metric_key, measured_at desc);

alter table public.health_measurements enable row level security;
drop policy if exists health_measurements_select_own on public.health_measurements;
create policy health_measurements_select_own on public.health_measurements
    for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists health_measurements_insert_own on public.health_measurements;
create policy health_measurements_insert_own on public.health_measurements
    for insert to authenticated with check (user_id = (select auth.uid()));
drop policy if exists health_measurements_update_own on public.health_measurements;
create policy health_measurements_update_own on public.health_measurements
    for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
revoke all on public.health_measurements from anon, authenticated;
grant select, insert, update on public.health_measurements to authenticated;

create or replace function public.sync_healthkit_measurements(p_samples jsonb)
returns integer
language plpgsql
security invoker
set search_path = public
as $$
declare
    inserted_count integer := 0;
begin
    if auth.uid() is null then raise exception 'Authentication required'; end if;
    if jsonb_typeof(p_samples) <> 'array' then raise exception 'Samples must be a JSON array'; end if;
    if jsonb_array_length(p_samples) > 2000 then raise exception 'A maximum of 2000 samples may be synced at once'; end if;

    with incoming as (
        select *
        from jsonb_to_recordset(p_samples) as x(
            metric_key text, numeric_value numeric, text_value text, unit text,
            measured_at timestamptz, ended_at timestamptz, source text, source_record_id text
        )
    ), valid as (
        select * from incoming
        where metric_key in (
            'heart_rate','exercise_minutes','walking_running_distance','weight',
            'blood_pressure_systolic','blood_pressure_diastolic','oxygen_saturation',
            'heart_rate_variability_sdnn','respiratory_rate','body_temperature','sleep_stage'
        )
          and unit is not null and measured_at is not null and ended_at >= measured_at
          and source_record_id is not null
          and ((numeric_value is not null and text_value is null) or (numeric_value is null and text_value is not null))
    ), upserted as (
        insert into public.health_measurements (
            user_id, metric_key, numeric_value, text_value, unit,
            measured_at, ended_at, source, source_record_id, updated_at
        )
        select auth.uid(), metric_key, numeric_value, text_value, unit,
               measured_at, ended_at, coalesce(nullif(source,''),'apple_health'),
               source_record_id, now()
        from valid
        on conflict (user_id, source, source_record_id) do update set
            metric_key = excluded.metric_key,
            numeric_value = excluded.numeric_value,
            text_value = excluded.text_value,
            unit = excluded.unit,
            measured_at = excluded.measured_at,
            ended_at = excluded.ended_at,
            updated_at = now()
        returning 1
    )
    select count(*) into inserted_count from upserted;
    return inserted_count;
end;
$$;

revoke all on function public.sync_healthkit_measurements(jsonb) from public, anon;
grant execute on function public.sync_healthkit_measurements(jsonb) to authenticated;
