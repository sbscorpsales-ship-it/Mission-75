-- Shared, optimistic-concurrency profile contract for GATIVX iOS, Android and Web Hub.
-- Additive migration: preserves existing member values and introduces no fabricated data.

alter table public.profiles
  add column if not exists profile_version bigint;

update public.profiles
set profile_version = 1
where profile_version is null;

alter table public.profiles
  alter column profile_version set default 1,
  alter column profile_version set not null;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'profiles_profile_version_positive'
      and conrelid = 'public.profiles'::regclass
  ) then
    alter table public.profiles
      add constraint profiles_profile_version_positive check (profile_version >= 1);
  end if;
end
$$;

create table if not exists public.profile_change_audit (
  id bigint generated always as identity primary key,
  profile_id uuid not null references auth.users(id) on delete cascade,
  actor_user_id uuid not null references auth.users(id) on delete cascade,
  previous_version bigint not null,
  new_version bigint not null,
  changed_fields text[] not null default '{}',
  changed_at timestamptz not null default now(),
  constraint profile_change_audit_version_step check (new_version = previous_version + 1)
);

create index if not exists profile_change_audit_profile_changed_at_idx
  on public.profile_change_audit(profile_id, changed_at desc);

alter table public.profile_change_audit enable row level security;
revoke all on public.profile_change_audit from public, anon, authenticated;

create or replace function public.gativx_profiles_version_before_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.profile_version := old.profile_version + 1;
  new.updated_at := now();
  return new;
end;
$$;

revoke all on function public.gativx_profiles_version_before_update() from public, anon, authenticated;

create or replace function public.gativx_profiles_audit_after_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_changed_fields text[] := array[]::text[];
begin
  if new.display_name is distinct from old.display_name then v_changed_fields := array_append(v_changed_fields, 'display_name'); end if;
  if new.date_of_birth is distinct from old.date_of_birth then v_changed_fields := array_append(v_changed_fields, 'date_of_birth'); end if;
  if new.gender is distinct from old.gender then v_changed_fields := array_append(v_changed_fields, 'gender'); end if;
  if new.height_cm is distinct from old.height_cm then v_changed_fields := array_append(v_changed_fields, 'height_cm'); end if;
  if new.current_weight_kg is distinct from old.current_weight_kg then v_changed_fields := array_append(v_changed_fields, 'current_weight_kg'); end if;
  if new.target_weight_kg is distinct from old.target_weight_kg then v_changed_fields := array_append(v_changed_fields, 'target_weight_kg'); end if;
  if new.starting_weight_kg is distinct from old.starting_weight_kg then v_changed_fields := array_append(v_changed_fields, 'starting_weight_kg'); end if;
  if new.primary_wellness_goal is distinct from old.primary_wellness_goal then v_changed_fields := array_append(v_changed_fields, 'primary_wellness_goal'); end if;
  if new.goal_type is distinct from old.goal_type then v_changed_fields := array_append(v_changed_fields, 'goal_type'); end if;
  if new.goal_duration is distinct from old.goal_duration then v_changed_fields := array_append(v_changed_fields, 'goal_duration'); end if;
  if new.goal_purpose is distinct from old.goal_purpose then v_changed_fields := array_append(v_changed_fields, 'goal_purpose'); end if;
  if new.goal_feeling is distinct from old.goal_feeling then v_changed_fields := array_append(v_changed_fields, 'goal_feeling'); end if;
  if new.goal_text is distinct from old.goal_text then v_changed_fields := array_append(v_changed_fields, 'goal_text'); end if;
  if new.activity_level is distinct from old.activity_level then v_changed_fields := array_append(v_changed_fields, 'activity_level'); end if;
  if cardinality(v_changed_fields) > 0 then
    insert into public.profile_change_audit(profile_id, actor_user_id, previous_version, new_version, changed_fields)
    values (new.id, coalesce(auth.uid(), new.id), old.profile_version, new.profile_version, v_changed_fields);
  end if;
  return new;
end;
$$;

revoke all on function public.gativx_profiles_audit_after_update() from public, anon, authenticated;

drop trigger if exists gativx_profiles_version_before_update on public.profiles;
create trigger gativx_profiles_version_before_update
before update on public.profiles
for each row execute function public.gativx_profiles_version_before_update();

drop trigger if exists gativx_profiles_audit_after_update on public.profiles;
create trigger gativx_profiles_audit_after_update
after update on public.profiles
for each row execute function public.gativx_profiles_audit_after_update();

create or replace function public.gativx_save_member_profile(
  p_expected_profile_version bigint,
  p_profile jsonb
)
returns setof public.profiles
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_current_version bigint;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if p_profile is null or jsonb_typeof(p_profile) <> 'object' then
    raise exception 'Profile payload must be a JSON object' using errcode = '22023';
  end if;
  if nullif(p_profile->>'id', '') is distinct from v_user_id::text then
    raise exception 'Profile owner does not match authenticated member' using errcode = '42501';
  end if;
  if p_expected_profile_version is null or p_expected_profile_version < 1 then
    raise exception 'A valid expected profile version is required' using errcode = '22023';
  end if;

  select profile_version into v_current_version
  from public.profiles
  where id = v_user_id
  for update;

  if not found then
    raise exception 'Member profile not found' using errcode = 'P0002';
  end if;
  if v_current_version <> p_expected_profile_version then
    raise exception 'Profile version conflict: refresh before saving' using errcode = '40001';
  end if;

  return query
  update public.profiles as p
  set display_name = case when p_profile ? 'display_name' then nullif(p_profile->>'display_name', '') else p.display_name end,
      date_of_birth = case when p_profile ? 'date_of_birth' then nullif(p_profile->>'date_of_birth', '')::date else p.date_of_birth end,
      gender = case when p_profile ? 'gender' then nullif(p_profile->>'gender', '') else p.gender end,
      height_cm = case when p_profile ? 'height_cm' then nullif(p_profile->>'height_cm', '')::numeric else p.height_cm end,
      current_weight_kg = case when p_profile ? 'current_weight_kg' then nullif(p_profile->>'current_weight_kg', '')::numeric else p.current_weight_kg end,
      target_weight_kg = case when p_profile ? 'target_weight_kg' then nullif(p_profile->>'target_weight_kg', '')::numeric else p.target_weight_kg end,
      starting_weight_kg = case when p_profile ? 'starting_weight_kg' then nullif(p_profile->>'starting_weight_kg', '')::numeric else p.starting_weight_kg end,
      primary_wellness_goal = case when p_profile ? 'primary_wellness_goal' then nullif(p_profile->>'primary_wellness_goal', '') else p.primary_wellness_goal end
  where p.id = v_user_id
  returning p.*;
end;
$$;

revoke all on function public.gativx_save_member_profile(bigint, jsonb) from public, anon;
grant execute on function public.gativx_save_member_profile(bigint, jsonb) to authenticated;

notify pgrst, 'reload schema';
