-- Add measured Android Health Connect weight to the shared telemetry contract.
-- This is additive: it replaces only the authenticated sync RPC and does not
-- alter or delete existing health records.
create or replace function public.sync_telemetry_measurements(p_samples jsonb)
returns integer
language plpgsql
security invoker
set search_path = public
as $$
declare
    synced_count integer := 0;
begin
    if auth.uid() is null then raise exception 'Authentication required'; end if;
    if jsonb_typeof(p_samples) <> 'array' then raise exception 'Samples must be a JSON array'; end if;
    if jsonb_array_length(p_samples) > 2000 then raise exception 'A maximum of 2000 samples may be synced at once'; end if;

    with incoming as (
        select * from jsonb_to_recordset(p_samples) as x(
            member_id uuid, source_device text, source_platform text,
            metric_type text, value jsonb, unit text, recorded_at timestamptz,
            ended_at timestamptz, source_record_id text
        )
    ), valid as (
        select * from incoming
        where metric_type in ('heart_rate','spo2','bp_systolic','bp_diastolic','sleep_stage','weight')
          and source_platform in ('apple_healthkit','android_health_connect')
          and nullif(trim(source_device),'') is not null
          and unit is not null and recorded_at is not null
          and coalesce(ended_at,recorded_at) >= recorded_at
          and source_record_id is not null
          and ((metric_type='sleep_stage' and jsonb_typeof(value)='string')
               or (metric_type<>'sleep_stage' and jsonb_typeof(value)='number'))
          and (metric_type <> 'weight' or (unit='kg' and (value #>> '{}')::numeric between 20 and 500))
          and (
              member_id is null or exists (
                  select 1 from public.family_members fm
                  where fm.owner_user_id=auth.uid()
                    and fm.id=incoming.member_id
                    and fm.relationship_status='verified'
                    and fm.verified_at is not null
              )
          )
    ), upserted as (
        insert into public.health_measurements (
            user_id, member_id, metric_key, numeric_value, text_value, unit,
            measured_at, ended_at, source, source_record_id,
            source_device, source_platform, metric_type, value, recorded_at, updated_at
        )
        select auth.uid(), member_id,
            case metric_type
                when 'spo2' then 'oxygen_saturation'
                when 'bp_systolic' then 'blood_pressure_systolic'
                when 'bp_diastolic' then 'blood_pressure_diastolic'
                else metric_type end,
            case when jsonb_typeof(value)='number' then (value #>> '{}')::numeric else null end,
            case when jsonb_typeof(value)='string' then value #>> '{}' else null end,
            unit, recorded_at, coalesce(ended_at,recorded_at), source_platform,
            coalesce(member_id::text,'owner')||':'||source_device||':'||source_record_id,
            source_device, source_platform, metric_type, value, recorded_at, now()
        from valid
        on conflict (user_id, source, source_record_id) do update set
            member_id=excluded.member_id,
            metric_key=excluded.metric_key,
            numeric_value=excluded.numeric_value,
            text_value=excluded.text_value,
            unit=excluded.unit,
            measured_at=excluded.measured_at,
            ended_at=excluded.ended_at,
            source_device=excluded.source_device,
            source_platform=excluded.source_platform,
            metric_type=excluded.metric_type,
            value=excluded.value,
            recorded_at=excluded.recorded_at,
            updated_at=now()
        returning 1
    )
    select count(*) into synced_count from upserted;
    return synced_count;
end;
$$;
