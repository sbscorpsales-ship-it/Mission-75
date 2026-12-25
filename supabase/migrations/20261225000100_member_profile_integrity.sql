-- GATIVX Member Identity & Health Data Integrity
-- SOURCE ONLY: review and approve before applying to any Supabase environment.
-- This migration does not alter Auth/OTP configuration.

alter table public.profiles
  add column if not exists profile_version bigint not null default 1;

create table if not exists public.profile_audit_log (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references auth.users(id) on delete restrict,
  actor_user_id uuid,
  old_profile_version bigint,
  new_profile_version bigint not null,
  changed_fields text[] not null default '{}',
  old_values jsonb not null default '{}'::jsonb,
  new_values jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists profile_audit_log_member_created_idx
  on public.profile_audit_log (member_id, created_at desc);

alter table public.profile_audit_log enable row level security;
drop policy if exists profile_audit_log_select_own on public.profile_audit_log;
create policy profile_audit_log_select_own
  on public.profile_audit_log for select
  using (auth.uid() = member_id);

-- No client INSERT/UPDATE/DELETE policies: only the SECURITY DEFINER trigger appends rows.

create table if not exists public.gativx_health_analysis_records (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references auth.users(id) on delete restrict,
  profile_version bigint not null check (profile_version > 0),
  measurement_refs jsonb not null default '[]'::jsonb,
  analysis_payload jsonb not null,
  created_at timestamptz not null default now()
);

create index if not exists gativx_health_analysis_member_created_idx
  on public.gativx_health_analysis_records (member_id, created_at desc);
create index if not exists gativx_health_analysis_profile_version_idx
  on public.gativx_health_analysis_records (member_id, profile_version);

alter table public.gativx_health_analysis_records enable row level security;
drop policy if exists gativx_health_analysis_select_own on public.gativx_health_analysis_records;
create policy gativx_health_analysis_select_own
  on public.gativx_health_analysis_records for select
  using (auth.uid() = member_id);
drop policy if exists gativx_health_analysis_insert_own on public.gativx_health_analysis_records;
create policy gativx_health_analysis_insert_own
  on public.gativx_health_analysis_records for insert
  with check (auth.uid() = member_id);

grant select on public.profile_audit_log to authenticated;
revoke insert, update, delete on public.profile_audit_log from anon, authenticated;
grant select, insert on public.gativx_health_analysis_records to authenticated;
revoke update, delete on public.gativx_health_analysis_records from anon, authenticated;

create or replace function public.gativx_profile_version_before_write()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if tg_op = 'INSERT' then
    new.profile_version := greatest(coalesce(new.profile_version, 1), 1);
  else
    -- Clients must PATCH with id + expected profile_version. The trigger owns the increment.
    new.profile_version := old.profile_version + 1;
  end if;
  return new;
end;
$$;

drop trigger if exists gativx_profile_version_before_write on public.profiles;
create trigger gativx_profile_version_before_write
before insert or update on public.profiles
for each row execute function public.gativx_profile_version_before_write();

create or replace function public.gativx_profile_audit_after_write()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  old_doc jsonb := '{}'::jsonb;
  new_doc jsonb;
  changed text[];
  old_changed jsonb := '{}'::jsonb;
  new_changed jsonb := '{}'::jsonb;
  actor uuid;
begin
  new_doc := to_jsonb(new);
  if tg_op = 'UPDATE' then
    old_doc := to_jsonb(old);
  end if;

  select coalesce(array_agg(k order by k), '{}')
    into changed
  from (
    select key as k
    from jsonb_each(new_doc)
    union
    select key as k
    from jsonb_each(old_doc)
  ) keys
  where old_doc -> keys.k is distinct from new_doc -> keys.k;

  select coalesce(jsonb_object_agg(key, value), '{}'::jsonb)
    into old_changed
  from jsonb_each(old_doc)
  where key = any(changed);

  select coalesce(jsonb_object_agg(key, value), '{}'::jsonb)
    into new_changed
  from jsonb_each(new_doc)
  where key = any(changed);

  actor := auth.uid();
  insert into public.profile_audit_log (
    member_id, actor_user_id, old_profile_version, new_profile_version,
    changed_fields, old_values, new_values
  ) values (
    new.id, actor,
    case when tg_op = 'UPDATE' then old.profile_version else null end,
    new.profile_version, changed, old_changed, new_changed
  );
  return new;
end;
$$;

drop trigger if exists gativx_profile_audit_after_write on public.profiles;
create trigger gativx_profile_audit_after_write
after insert or update on public.profiles
for each row execute function public.gativx_profile_audit_after_write();

-- Historical analysis rows intentionally reference a profile version, not a mutable
-- profile snapshot. Measurement records remain untouched when profile values change.
