-- Preserve the existing required target weight when clients submit an empty optional field.
-- This keeps the profiles.target_weight_kg NOT NULL contract intact across all clients.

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
      target_weight_kg = case
        when p_profile ? 'target_weight_kg'
          and nullif(p_profile->>'target_weight_kg', '') is not null
          then (p_profile->>'target_weight_kg')::numeric
        else p.target_weight_kg
      end,
      starting_weight_kg = case when p_profile ? 'starting_weight_kg' then nullif(p_profile->>'starting_weight_kg', '')::numeric else p.starting_weight_kg end,
      primary_wellness_goal = case when p_profile ? 'primary_wellness_goal' then nullif(p_profile->>'primary_wellness_goal', '') else p.primary_wellness_goal end
  where p.id = v_user_id
  returning p.*;
end;
$$;

revoke all on function public.gativx_save_member_profile(bigint, jsonb) from public, anon;
grant execute on function public.gativx_save_member_profile(bigint, jsonb) to authenticated;

notify pgrst, 'reload schema';
