-- GATIVX Guru: account-scoped AI consent, persistent coaching memory and conversation history.
-- Applied to the active GATIVX Supabase project as migration 20270101173625.

create table if not exists public.guru_member_preferences (
  user_id uuid primary key references auth.users(id) on delete cascade,
  ai_personalization_consent boolean not null default false,
  consent_version text,
  consented_at timestamptz,
  language text not null default 'en-IN'
    check (language in ('en-IN','hi-IN','mr-IN','kn-IN')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint guru_consent_timestamp_check
    check (
      (ai_personalization_consent = false and consented_at is null)
      or
      (ai_personalization_consent = true and consented_at is not null and consent_version is not null)
    )
);

create table if not exists public.guru_member_memory (
  user_id uuid primary key references auth.users(id) on delete cascade,
  memory_summary text not null default '',
  updated_at timestamptz not null default now(),
  constraint guru_memory_summary_length check (char_length(memory_summary) <= 12000)
);

create table if not exists public.guru_conversation_messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (role in ('member','guru')),
  content text not null check (char_length(content) between 1 and 8000),
  language text not null default 'en-IN'
    check (language in ('en-IN','hi-IN','mr-IN','kn-IN')),
  created_at timestamptz not null default now()
);

create index if not exists guru_conversation_messages_user_created_idx
  on public.guru_conversation_messages (user_id, created_at desc);

alter table public.guru_member_preferences enable row level security;
alter table public.guru_member_memory enable row level security;
alter table public.guru_conversation_messages enable row level security;

drop policy if exists guru_preferences_select_own on public.guru_member_preferences;
create policy guru_preferences_select_own
  on public.guru_member_preferences for select to authenticated
  using ((select auth.uid()) = user_id);
drop policy if exists guru_preferences_insert_own on public.guru_member_preferences;
create policy guru_preferences_insert_own
  on public.guru_member_preferences for insert to authenticated
  with check ((select auth.uid()) = user_id);
drop policy if exists guru_preferences_update_own on public.guru_member_preferences;
create policy guru_preferences_update_own
  on public.guru_member_preferences for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists guru_memory_select_own on public.guru_member_memory;
create policy guru_memory_select_own
  on public.guru_member_memory for select to authenticated
  using ((select auth.uid()) = user_id);
drop policy if exists guru_memory_insert_own on public.guru_member_memory;
create policy guru_memory_insert_own
  on public.guru_member_memory for insert to authenticated
  with check ((select auth.uid()) = user_id);
drop policy if exists guru_memory_update_own on public.guru_member_memory;
create policy guru_memory_update_own
  on public.guru_member_memory for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
drop policy if exists guru_memory_delete_own on public.guru_member_memory;
create policy guru_memory_delete_own
  on public.guru_member_memory for delete to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists guru_messages_select_own on public.guru_conversation_messages;
create policy guru_messages_select_own
  on public.guru_conversation_messages for select to authenticated
  using ((select auth.uid()) = user_id);
drop policy if exists guru_messages_insert_own on public.guru_conversation_messages;
create policy guru_messages_insert_own
  on public.guru_conversation_messages for insert to authenticated
  with check ((select auth.uid()) = user_id);
drop policy if exists guru_messages_delete_own on public.guru_conversation_messages;
create policy guru_messages_delete_own
  on public.guru_conversation_messages for delete to authenticated
  using ((select auth.uid()) = user_id);

revoke all on public.guru_member_preferences from public, anon;
revoke all on public.guru_member_memory from public, anon;
revoke all on public.guru_conversation_messages from public, anon;
grant select, insert, update on public.guru_member_preferences to authenticated;
grant select, insert, update, delete on public.guru_member_memory to authenticated;
grant select, insert, delete on public.guru_conversation_messages to authenticated;

comment on table public.guru_member_preferences is
  'Member-owned GATIVX Guru AI consent and language preferences. AI consent is opt-in and off by default.';
comment on table public.guru_member_memory is
  'Private member-owned GATIVX Guru coaching memory summary. Never shared with other members.';
comment on table public.guru_conversation_messages is
  'Private member-owned GATIVX Guru conversation history shared across authenticated GATIVX clients.';
