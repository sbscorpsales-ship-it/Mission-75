-- Idempotent, atomic water-intake events shared by Web, iOS and Android.
create table if not exists public.water_intake_operations (
  user_id uuid not null references auth.users(id) on delete cascade,
  operation_id uuid not null,
  log_date date not null,
  amount_ml integer not null check (amount_ml between 1 and 5000),
  created_at timestamptz not null default now(),
  primary key (user_id, operation_id)
);
alter table public.water_intake_operations enable row level security;
revoke all on public.water_intake_operations from public, anon, authenticated;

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
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if p_operation_id is null then
    raise exception 'Operation ID is required' using errcode = '22023';
  end if;
  if p_log_date is null or p_log_date > (now() at time zone 'UTC')::date then
    raise exception 'Water log date must be today or earlier' using errcode = '22007';
  end if;
  if p_amount_ml is null or p_amount_ml < 1 or p_amount_ml > 5000 then
    raise exception 'Water amount must be between 1 and 5000 ml' using errcode = '22023';
  end if;

  insert into public.water_intake_operations(user_id, operation_id, log_date, amount_ml)
  values (v_user_id, p_operation_id, p_log_date, p_amount_ml)
  on conflict (user_id, operation_id) do nothing;
  get diagnostics v_inserted = row_count;

  if v_inserted = 0 then
    select * into v_existing
    from public.water_intake_operations
    where user_id = v_user_id and operation_id = p_operation_id;
    if not found or v_existing.log_date <> p_log_date or v_existing.amount_ml <> p_amount_ml then
      raise exception 'Operation ID was already used with different water details' using errcode = '22023';
    end if;
    select d.water_ml into v_total
    from public.daily_logs d
    where d.user_id = v_user_id and d.log_date = p_log_date;
    return query select p_log_date, coalesce(v_total, 0), true;
    return;
  end if;

  insert into public.daily_logs(user_id, log_date, water_ml)
  values (v_user_id, p_log_date, p_amount_ml)
  on conflict (user_id, log_date) do update
  set water_ml = coalesce(public.daily_logs.water_ml, 0) + excluded.water_ml,
      updated_at = now()
  returning public.daily_logs.water_ml into v_total;

  return query select p_log_date, v_total, false;
end;
$$;

revoke all on function public.add_water_intake(uuid, date, integer) from public, anon;
grant execute on function public.add_water_intake(uuid, date, integer) to authenticated;
notify pgrst, 'reload schema';
