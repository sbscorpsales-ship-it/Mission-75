-- GATIVX Release 1: shared, auditable hydration event history.
-- Additive migration: preserves existing daily_logs and water_intake_operations rows.
create table if not exists public.hydration_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  operation_id uuid not null,
  log_date date not null,
  amount_ml integer not null check (amount_ml between 1 and 5000),
  created_at timestamptz not null default now(),
  reversed_at timestamptz,
  unique (user_id, operation_id)
);

create index if not exists hydration_logs_owner_day_created_idx
  on public.hydration_logs (user_id, log_date, created_at desc);

alter table public.hydration_logs enable row level security;
drop policy if exists hydration_logs_select_own on public.hydration_logs;
create policy hydration_logs_select_own on public.hydration_logs
  for select to authenticated using (auth.uid() = user_id);
revoke all on public.hydration_logs from public, anon, authenticated;
grant select on public.hydration_logs to authenticated;

create or replace function public.add_water_intake(
  p_operation_id uuid,
  p_log_date date,
  p_amount_ml integer
)
returns table (log_date date, water_ml integer, duplicate boolean)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_existing public.water_intake_operations%rowtype;
  v_inserted integer;
  v_total integer;
begin
  if v_user_id is null then raise exception 'Authentication required' using errcode = '28000'; end if;
  if p_operation_id is null then raise exception 'Operation ID is required' using errcode = '22023'; end if;
  if p_log_date is null or p_log_date > (now() at time zone 'UTC')::date then raise exception 'Water log date must be today or earlier' using errcode = '22007'; end if;
  if p_amount_ml is null or p_amount_ml < 1 or p_amount_ml > 5000 then raise exception 'Water amount must be between 1 and 5000 ml' using errcode = '22023'; end if;

  insert into public.water_intake_operations(user_id, operation_id, log_date, amount_ml)
  values (v_user_id, p_operation_id, p_log_date, p_amount_ml)
  on conflict (user_id, operation_id) do nothing;
  get diagnostics v_inserted = row_count;

  if v_inserted = 0 then
    select * into v_existing from public.water_intake_operations
    where user_id = v_user_id and operation_id = p_operation_id;
    if not found or v_existing.log_date <> p_log_date or v_existing.amount_ml <> p_amount_ml then
      raise exception 'Operation ID was already used with different water details' using errcode = '22023';
    end if;
    select d.water_ml into v_total from public.daily_logs as d
    where d.user_id = v_user_id and d.log_date = p_log_date;
    return query select p_log_date, coalesce(v_total, 0), true;
    return;
  end if;

  insert into public.hydration_logs(user_id, operation_id, log_date, amount_ml)
  values (v_user_id, p_operation_id, p_log_date, p_amount_ml);

  insert into public.daily_logs(user_id, log_date, water_ml)
  values (v_user_id, p_log_date, p_amount_ml)
  on conflict on constraint daily_logs_user_id_log_date_key do update
  set water_ml = coalesce(public.daily_logs.water_ml, 0) + excluded.water_ml,
      updated_at = now()
  returning public.daily_logs.water_ml into v_total;

  return query select p_log_date, v_total, false;
end;
$$;

create or replace function public.undo_water_intake(p_operation_id uuid)
returns table (log_date date, water_ml integer, already_undone boolean)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_log public.hydration_logs%rowtype;
  v_updated integer;
  v_total integer;
begin
  if v_user_id is null then raise exception 'Authentication required' using errcode = '28000'; end if;
  if p_operation_id is null then raise exception 'Operation ID is required' using errcode = '22023'; end if;

  select * into v_log from public.hydration_logs
  where user_id = v_user_id and operation_id = p_operation_id
  for update;
  if not found then raise exception 'Hydration entry not found' using errcode = 'P0002'; end if;
  if v_log.reversed_at is not null then
    select d.water_ml into v_total from public.daily_logs d
    where d.user_id = v_user_id and d.log_date = v_log.log_date;
    return query select v_log.log_date, coalesce(v_total, 0), true;
    return;
  end if;

  update public.hydration_logs set reversed_at = now()
  where user_id = v_user_id and operation_id = p_operation_id and reversed_at is null;
  get diagnostics v_updated = row_count;
  if v_updated = 1 then
    update public.daily_logs
    set water_ml = greatest(0, coalesce(water_ml, 0) - v_log.amount_ml),
        updated_at = now()
    where user_id = v_user_id and log_date = v_log.log_date
    returning daily_logs.water_ml into v_total;
  end if;
  return query select v_log.log_date, coalesce(v_total, 0), v_updated = 0;
end;
$$;

revoke all on function public.add_water_intake(uuid, date, integer) from public, anon;
grant execute on function public.add_water_intake(uuid, date, integer) to authenticated;
revoke all on function public.undo_water_intake(uuid) from public, anon;
grant execute on function public.undo_water_intake(uuid) to authenticated;
notify pgrst, 'reload schema';
