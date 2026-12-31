-- GATIVX normalized, account-scoped health telemetry.
-- Preserves the original iOS sync_healthkit_measurements(jsonb) RPC payload and signature.
-- Family-member links are provisioned only by the verified family enrollment backend/service role.
-- No client may invent a member_id or attach another household's telemetry.

create table if not exists public.family_members (
    id uuid primary key default gen_random_uuid(),
    owner_user_id uuid not null references auth.users(id) on delete cascade,
    display_name text not null,
    relationship_status text not null default 'pending'
        check (relationship_status in ('pending','verified','revoked')),
    verified_at timestamptz,
    created_at timestamptz not null default now(),
    unique (owner_user_id, id),
    constraint family_members_verified_timestamp check (
        (relationship_status = 'verified' and verified_at is not null)
        or relationship_status <> 'verified'
    )
);

alter table public.family_members enable row level security;
drop policy if exists family_members_select_owner on public.family_members;
create policy family_members_select_owner on public.family_members
    for select to authenticated
    using (owner_user_id = (select auth.uid()));
revoke all on public.family_members from anon, authenticated;
grant select on public.family_members to authenticated;
grant all on public.family_members to service_role;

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
    updated_at timestamptz not null default now()
);

alter table public.health_measurements
    add column if not exists member_id uuid,
    add column if not exists source_device text,
    add column if not exists source_platform text,
    add column if not exists metric_type text,
    add column if not exists value jsonb,
    add column if not exists recorded_at timestamptz;

update public.health_measurements
set metric_type = coalesce(metric_type, case metric_key
        when 'oxygen_saturation' then 'spo2'
        when 'blood_pressure_systolic' then 'bp_systolic'
        when 'blood_pressure_diastolic' then 'bp_diastolic'
        else metric_key end),
    value = coalesce(value, case when text_value is not null then to_jsonb(text_value)
                                 else to_jsonb(numeric_value) end),
    recorded_at = coalesce(recorded_at, measured_at),
    source_device = coalesce(nullif(source_device,''), nullif(source,''), 'unknown device'),
    source_platform = coalesce(nullif(source_platform,''), case
        when lower(coalesce(source,'')) in ('apple_health','apple_healthkit') then 'apple_healthkit'
        when lower(coalesce(source,'')) in ('health_connect','android_health_connect') then 'android_health_connect'
        else 'apple_healthkit' end)
where metric_type is null or value is null or recorded_at is null
   or source_device is null or source_platform is null or source_platform = 'legacy';

alter table public.health_measurements
    alter column metric_type set not null,
    alter column value set not null,
    alter column recorded_at set not null,
    alter column source_device set default 'unknown device',
    alter column source_device set not null,
    alter column source_platform set default 'legacy',
    alter column source_platform set not null;

do $$
begin
    if not exists (select 1 from pg_constraint where conname='health_measurements_family_member_fk') then
        alter table public.health_measurements
            add constraint health_measurements_family_member_fk
            foreign key (user_id, member_id)
            references public.family_members(owner_user_id, id)
            on delete restrict;
    end if;
    if not exists (select 1 from pg_constraint where conname='health_measurements_metric_type_check') then
        alter table public.health_measurements
            add constraint health_measurements_metric_type_check check (metric_type in (
                'heart_rate','spo2','bp_systolic','bp_diastolic','sleep_stage',
                'exercise_minutes','walking_running_distance','weight',
                'heart_rate_variability_sdnn','respiratory_rate','body_temperature'
            ));
    end if;
    if not exists (select 1 from pg_constraint where conname='health_measurements_value_type_check') then
        alter table public.health_measurements
            add constraint health_measurements_value_type_check check (
                (metric_type = 'sleep_stage' and jsonb_typeof(value) = 'string')
                or (metric_type <> 'sleep_stage' and jsonb_typeof(value) = 'number')
            );
    end if;
    if not exists (select 1 from pg_constraint where conname='health_measurements_valid_interval') then
        alter table public.health_measurements
            add constraint health_measurements_valid_interval check (ended_at >= measured_at);
    end if;
    if not exists (select 1 from pg_constraint where conname='health_measurements_one_value') then
        alter table public.health_measurements
            add constraint health_measurements_one_value check (
                (numeric_value is not null and text_value is null)
                or (numeric_value is null and text_value is not null)
            );
    end if;
    if not exists (select 1 from pg_constraint where conname='health_measurements_unit_check') then
        alter table public.health_measurements
            add constraint health_measurements_unit_check check (
                (metric_type='heart_rate' and unit in ('bpm','count/min'))
                or (metric_type='spo2' and unit='percent')
                or (metric_type in ('bp_systolic','bp_diastolic') and unit='mmHg')
                or (metric_type='sleep_stage' and unit='stage')
                or metric_type not in ('heart_rate','spo2','bp_systolic','bp_diastolic','sleep_stage')
            );
    end if;
    if not exists (select 1 from pg_constraint where conname='health_measurements_value_range_check') then
        alter table public.health_measurements
            add constraint health_measurements_value_range_check check (
                case
                    when metric_type='heart_rate' then (value #>> '{}')::numeric between 0 and 300
                    when metric_type='spo2' then (value #>> '{}')::numeric between 0 and 100
                    when metric_type in ('bp_systolic','bp_diastolic') then (value #>> '{}')::numeric between 0 and 400
                    else true
                end
            );
    end if;
end $$;

-- Compatibility trigger also protects older Android/iOS builds that still POST legacy columns.
create or replace function public.normalize_health_measurement_legacy_row()
returns trigger
language plpgsql
set search_path = public
as $$
begin
    if new.metric_type is null then
        new.metric_type := case new.metric_key
            when 'oxygen_saturation' then 'spo2'
            when 'blood_pressure_systolic' then 'bp_systolic'
            when 'blood_pressure_diastolic' then 'bp_diastolic'
            else new.metric_key end;
    end if;
    if new.value is null then
        new.value := case when new.text_value is not null then to_jsonb(new.text_value)
                          else to_jsonb(new.numeric_value) end;
    end if;
    if new.recorded_at is null then new.recorded_at := new.measured_at; end if;
    if new.source_device is null or new.source_device = 'unknown device' then
        new.source_device := coalesce(nullif(new.source,''),'unknown device');
    end if;
    if new.source_platform is null or new.source_platform = 'legacy' then
        new.source_platform := case lower(coalesce(new.source,''))
            when 'health_connect' then 'android_health_connect'
            when 'android_health_connect' then 'android_health_connect'
            when 'apple_health' then 'apple_healthkit'
            when 'apple_healthkit' then 'apple_healthkit'
            else 'apple_healthkit' end;
    end if;
    return new;
end;
$$;

drop trigger if exists health_measurements_normalize_legacy on public.health_measurements;
create trigger health_measurements_normalize_legacy
    before insert or update on public.health_measurements
    for each row execute function public.normalize_health_measurement_legacy_row();

create unique index if not exists health_measurements_source_record_unique
    on public.health_measurements(user_id, source, source_record_id);
create index if not exists health_measurements_user_metric_time_idx
    on public.health_measurements(user_id, member_id, metric_type, recorded_at desc);
create index if not exists health_measurements_source_device_time_idx
    on public.health_measurements(user_id, source_platform, source_device, recorded_at desc);

alter table public.health_measurements enable row level security;
drop policy if exists health_measurements_select_own on public.health_measurements;
drop policy if exists health_measurements_insert_own on public.health_measurements;
drop policy if exists health_measurements_update_own on public.health_measurements;
drop policy if exists health_measurements_select_valid_member on public.health_measurements;
drop policy if exists health_measurements_insert_valid_member on public.health_measurements;
drop policy if exists health_measurements_update_valid_member on public.health_measurements;

create policy health_measurements_select_valid_member on public.health_measurements
    for select to authenticated
    using (
        user_id = (select auth.uid())
        and (
            member_id is null
            or exists (
                select 1 from public.family_members fm
                where fm.owner_user_id = (select auth.uid())
                  and fm.id = health_measurements.member_id
                  and fm.relationship_status = 'verified'
                  and fm.verified_at is not null
            )
        )
    );

create policy health_measurements_insert_valid_member on public.health_measurements
    for insert to authenticated
    with check (
        user_id = (select auth.uid())
        and (
            member_id is null
            or exists (
                select 1 from public.family_members fm
                where fm.owner_user_id = (select auth.uid())
                  and fm.id = health_measurements.member_id
                  and fm.relationship_status = 'verified'
                  and fm.verified_at is not null
            )
        )
    );

create policy health_measurements_update_valid_member on public.health_measurements
    for update to authenticated
    using (
        user_id = (select auth.uid())
        and (
            member_id is null
            or exists (
                select 1 from public.family_members fm
                where fm.owner_user_id = (select auth.uid())
                  and fm.id = health_measurements.member_id
                  and fm.relationship_status = 'verified'
                  and fm.verified_at is not null
            )
        )
    )
    with check (
        user_id = (select auth.uid())
        and (
            member_id is null
            or exists (
                select 1 from public.family_members fm
                where fm.owner_user_id = (select auth.uid())
                  and fm.id = health_measurements.member_id
                  and fm.relationship_status = 'verified'
                  and fm.verified_at is not null
            )
        )
    );

revoke all on public.health_measurements from anon, authenticated;
grant select, insert, update on public.health_measurements to authenticated;
grant all on public.health_measurements to service_role;

-- Backward-compatible iOS RPC. Existing iOS payload keys and endpoint remain unchanged.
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
        select * from jsonb_to_recordset(p_samples) as x(
            metric_key text, numeric_value numeric, text_value text, unit text,
            measured_at timestamptz, ended_at timestamptz, source text, source_record_id text,
            source_device text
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
          and ((numeric_value is not null and text_value is null)
               or (numeric_value is null and text_value is not null))
    ), upserted as (
        insert into public.health_measurements (
            user_id, member_id, metric_key, numeric_value, text_value, unit,
            measured_at, ended_at, source, source_record_id,
            source_device, source_platform, metric_type, value, recorded_at, updated_at
        )
        select auth.uid(), null, metric_key, numeric_value, text_value, unit,
               measured_at, ended_at, coalesce(nullif(source,''),'apple_health'),
               source_record_id, coalesce(nullif(source_device,''),nullif(source,''),'Apple Health device'),
               'apple_healthkit',
               case metric_key
                   when 'oxygen_saturation' then 'spo2'
                   when 'blood_pressure_systolic' then 'bp_systolic'
                   when 'blood_pressure_diastolic' then 'bp_diastolic'
                   else metric_key end,
               case when text_value is not null then to_jsonb(text_value)
                    else to_jsonb(numeric_value) end,
               measured_at, now()
        from valid
        on conflict (user_id, source, source_record_id) do update set
            metric_key = excluded.metric_key,
            numeric_value = excluded.numeric_value,
            text_value = excluded.text_value,
            unit = excluded.unit,
            measured_at = excluded.measured_at,
            ended_at = excluded.ended_at,
            source_device = excluded.source_device,
            source_platform = excluded.source_platform,
            metric_type = excluded.metric_type,
            value = excluded.value,
            recorded_at = excluded.recorded_at,
            updated_at = now()
        returning 1
    )
    select count(*) into inserted_count from upserted;
    return inserted_count;
end;
$$;

-- Shared normalized RPC for Android Health Connect and future non-Apple sources.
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
        where metric_type in ('heart_rate','spo2','bp_systolic','bp_diastolic','sleep_stage')
          and source_platform in ('apple_healthkit','android_health_connect')
          and nullif(trim(source_device),'') is not null
          and unit is not null and recorded_at is not null
          and coalesce(ended_at,recorded_at) >= recorded_at
          and source_record_id is not null
          and ((metric_type='sleep_stage' and jsonb_typeof(value)='string')
               or (metric_type<>'sleep_stage' and jsonb_typeof(value)='number'))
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

create table if not exists public.health_source_status (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references auth.users(id) on delete cascade,
    member_id uuid,
    source_platform text not null check (source_platform in ('apple_healthkit','android_health_connect')),
    source_device text not null,
    status text not null check (status in ('unavailable','permission_needed','no_data','ready')),
    detail text,
    checked_at timestamptz not null default now(),
    constraint health_source_status_family_member_fk
        foreign key (user_id, member_id)
        references public.family_members(owner_user_id, id)
        on delete restrict
);

create index if not exists health_source_status_latest_idx
    on public.health_source_status(user_id, member_id, source_platform, checked_at desc);
alter table public.health_source_status enable row level security;
drop policy if exists health_source_status_select_valid_member on public.health_source_status;
drop policy if exists health_source_status_insert_valid_member on public.health_source_status;
create policy health_source_status_select_valid_member on public.health_source_status
    for select to authenticated
    using (
        user_id=(select auth.uid())
        and (member_id is null or exists (
            select 1 from public.family_members fm
            where fm.owner_user_id=(select auth.uid()) and fm.id=health_source_status.member_id
              and fm.relationship_status='verified' and fm.verified_at is not null
        ))
    );
create policy health_source_status_insert_valid_member on public.health_source_status
    for insert to authenticated
    with check (
        user_id=(select auth.uid())
        and (member_id is null or exists (
            select 1 from public.family_members fm
            where fm.owner_user_id=(select auth.uid()) and fm.id=health_source_status.member_id
              and fm.relationship_status='verified' and fm.verified_at is not null
        ))
    );
revoke all on public.health_source_status from anon, authenticated;
grant select, insert on public.health_source_status to authenticated;
grant all on public.health_source_status to service_role;

create or replace function public.report_health_source_status(
    p_source_platform text,
    p_source_device text,
    p_status text,
    p_member_id uuid default null,
    p_detail text default null
)
returns uuid
language plpgsql
security invoker
set search_path = public
as $$
declare
    status_id uuid;
begin
    if auth.uid() is null then raise exception 'Authentication required'; end if;
    if p_source_platform not in ('apple_healthkit','android_health_connect') then
        raise exception 'Unsupported health source';
    end if;
    if p_status not in ('unavailable','permission_needed','no_data','ready') then
        raise exception 'Unsupported health source status';
    end if;
    if nullif(trim(p_source_device),'') is null then raise exception 'source_device is required'; end if;
    if p_member_id is not null and not exists (
        select 1 from public.family_members fm
        where fm.owner_user_id=auth.uid() and fm.id=p_member_id
          and fm.relationship_status='verified' and fm.verified_at is not null
    ) then raise exception 'Family member relationship is not verified for this account'; end if;

    insert into public.health_source_status(
        user_id,member_id,source_platform,source_device,status,detail,checked_at
    ) values (
        auth.uid(),p_member_id,p_source_platform,p_source_device,p_status,left(p_detail,500),now()
    ) returning id into status_id;
    return status_id;
end;
$$;

revoke all on function public.sync_healthkit_measurements(jsonb) from public, anon;
revoke all on function public.sync_telemetry_measurements(jsonb) from public, anon;
revoke all on function public.report_health_source_status(text,text,text,uuid,text) from public, anon;
grant execute on function public.sync_healthkit_measurements(jsonb) to authenticated;
grant execute on function public.sync_telemetry_measurements(jsonb) to authenticated;
grant execute on function public.report_health_source_status(text,text,text,uuid,text) to authenticated;
