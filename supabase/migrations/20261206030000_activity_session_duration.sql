-- Forward migration for deployments that already applied the reconciled
-- activity-session RPC migration. This is source only; it is not applied to
-- production by this change.
alter table public.activity_sessions
  add column if not exists duration_seconds integer not null default 0;

alter table public.activity_sessions
  drop constraint if exists activity_sessions_duration_seconds_check;

alter table public.activity_sessions
  add constraint activity_sessions_duration_seconds_check
  check (duration_seconds between 0 and 86400);

-- Preserve the existing five-argument Core Motion RPC used by iOS. Its
-- duration is derived from the measured session timestamps, never guessed.
create or replace function public.sync_activity_session_steps(
  p_session_id uuid,
  p_activity text,
  p_started_at timestamptz,
  p_finished_at timestamptz,
  p_steps integer
)
returns void
language plpgsql
security invoker
set search_path = public
as $function$
declare
  v_user_id uuid := auth.uid();
  v_duration integer;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;
  if p_session_id is null
     or p_activity is null
     or length(trim(p_activity)) = 0
     or p_started_at is null
     or p_finished_at is null
     or p_finished_at < p_started_at
     or p_steps is null
     or p_steps < 0 then
    raise exception 'Invalid activity session data';
  end if;

  v_duration := greatest(0, least(86400, extract(epoch from (p_finished_at - p_started_at))::integer));

  insert into public.activity_sessions(
    user_id, session_id, activity, started_at, finished_at,
    duration_seconds, steps, source
  )
  values (
    v_user_id, p_session_id, trim(p_activity), p_started_at, p_finished_at,
    v_duration, p_steps, 'core_motion'
  )
  on conflict (user_id, session_id) do update
    set activity = excluded.activity,
        started_at = excluded.started_at,
        finished_at = excluded.finished_at,
        duration_seconds = excluded.duration_seconds,
        steps = excluded.steps,
        source = excluded.source;
end;
$function$;

-- Android sends the measured duration explicitly because its active session
-- store is the source of truth for elapsed recording time.
create or replace function public.sync_activity_session_steps(
  p_session_id uuid,
  p_activity text,
  p_started_at timestamptz,
  p_finished_at timestamptz,
  p_duration_seconds integer,
  p_steps integer
)
returns void
language plpgsql
security invoker
set search_path = public
as $function$
declare
  v_user_id uuid := auth.uid();
  v_source text;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;
  if p_session_id is null
     or p_activity is null
     or length(trim(p_activity)) = 0
     or p_started_at is null
     or p_finished_at is null
     or p_finished_at < p_started_at
     or p_duration_seconds is null
     or p_duration_seconds < 0
     or p_duration_seconds > 86400
     or p_steps is null
     or p_steps < 0 then
    raise exception 'Invalid activity session data';
  end if;

  v_source := case
    when p_steps > 0 then 'android_hardware_step_counter'
    else 'android_gps_route'
  end;

  insert into public.activity_sessions(
    user_id, session_id, activity, started_at, finished_at,
    duration_seconds, steps, source
  )
  values (
    v_user_id, p_session_id, trim(p_activity), p_started_at, p_finished_at,
    p_duration_seconds, p_steps, v_source
  )
  on conflict (user_id, session_id) do update
    set activity = excluded.activity,
        started_at = excluded.started_at,
        finished_at = excluded.finished_at,
        duration_seconds = excluded.duration_seconds,
        steps = excluded.steps,
        source = excluded.source;
end;
$function$;

revoke all on function public.sync_activity_session_steps(uuid, text, timestamptz, timestamptz, integer) from public, anon;
grant execute on function public.sync_activity_session_steps(uuid, text, timestamptz, timestamptz, integer) to authenticated;

revoke all on function public.sync_activity_session_steps(uuid, text, timestamptz, timestamptz, integer, integer) from public, anon;
grant execute on function public.sync_activity_session_steps(uuid, text, timestamptz, timestamptz, integer, integer) to authenticated;
