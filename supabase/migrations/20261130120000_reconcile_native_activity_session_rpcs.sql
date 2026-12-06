-- Reconcile the native activity-session schema and RPCs in the repository.
-- The live Supabase project already has these objects; this idempotent migration
-- makes the same authenticated, owner-scoped contract reproducible from source.

create table if not exists public.activity_sessions (
  user_id uuid not null references auth.users(id) on delete cascade,
  session_id uuid not null,
  activity text not null,
  started_at timestamptz not null,
  finished_at timestamptz not null,
  steps integer not null check (steps >= 0),
  source text not null default 'core_motion',
  created_at timestamptz not null default now(),
  route_points jsonb not null default '[]'::jsonb,
  primary key (user_id, session_id)
);

alter table public.activity_sessions enable row level security;

drop policy if exists "Users can insert their own activity sessions" on public.activity_sessions;
create policy "Users can insert their own activity sessions"
  on public.activity_sessions for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users can read their own activity sessions" on public.activity_sessions;
create policy "Users can read their own activity sessions"
  on public.activity_sessions for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users can update their own activity sessions" on public.activity_sessions;
create policy "Users can update their own activity sessions"
  on public.activity_sessions for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

revoke all on table public.activity_sessions from public, anon;
grant select, insert, update on table public.activity_sessions to authenticated;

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

  insert into public.activity_sessions(user_id, session_id, activity, started_at, finished_at, steps)
  values (v_user_id, p_session_id, trim(p_activity), p_started_at, p_finished_at, p_steps)
  on conflict (user_id, session_id) do update
    set activity = excluded.activity,
        started_at = excluded.started_at,
        finished_at = excluded.finished_at,
        steps = excluded.steps;
end;
$function$;

create or replace function public.sync_activity_session_route(
  p_session_id uuid,
  p_route_points jsonb
)
returns void
language plpgsql
security invoker
set search_path = public
as $function$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;
  if p_session_id is null
     or p_route_points is null
     or jsonb_typeof(p_route_points) <> 'array' then
    raise exception 'A session ID and route point array are required';
  end if;
  if jsonb_array_length(p_route_points) > 20000 then
    raise exception 'Route exceeds the supported point limit';
  end if;

  update public.activity_sessions
     set route_points = p_route_points
   where user_id = v_user_id and session_id = p_session_id;
  if not found then
    raise exception 'Activity session not found for this account';
  end if;
end;
$function$;

revoke all on function public.sync_activity_session_steps(uuid, text, timestamptz, timestamptz, integer) from public, anon;
grant execute on function public.sync_activity_session_steps(uuid, text, timestamptz, timestamptz, integer) to authenticated;

revoke all on function public.sync_activity_session_route(uuid, jsonb) from public, anon;
grant execute on function public.sync_activity_session_route(uuid, jsonb) to authenticated;
