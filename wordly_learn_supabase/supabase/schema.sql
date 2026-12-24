-- ============================================================================
-- Wordly Learn — Supabase PostgreSQL Schema & Row Level Security (RLS)
-- Paste and run this file first in: Supabase Dashboard -> SQL Editor -> New Query
-- ============================================================================

-- 1. User Profiles (linked 1-to-1 with Supabase Auth users)
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null default 'Learner' check (char_length(trim(name)) between 2 and 60),
  email text,
  auth_provider text not null default 'email' check (auth_provider in ('email', 'google')),
  avatar_url text,
  languages text[] not null default array['en', 'hi'] check (cardinality(languages) between 1 and 2),
  level text not null default 'intermediate' check (level in ('beginner', 'intermediate', 'advanced', 'professional')),
  difficulty text not null default 'easy' check (difficulty in ('easy', 'hard')),
  onboarded boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 2. Trilingual Vocabulary Bank (EN / HI / GU)
create table if not exists public.words (
  id bigint generated always as identity primary key,
  word text not null unique,
  length integer not null,
  phonetic text not null,
  pos text not null,
  level text not null check (level in ('beginner', 'intermediate', 'advanced', 'professional')),
  category text not null,
  occasion text not null,
  meaning_en text not null,
  meaning_hi text not null,
  meaning_gu text not null,
  synonyms text[] not null default '{}',
  antonyms text[] not null default '{}',
  example_en text not null,
  example_hi text not null,
  example_gu text not null,
  translations jsonb not null default '{}'::jsonb
);

create index if not exists idx_words_len_level on public.words (length, level);

-- 3. User Statistics & Streak Tracking
create table if not exists public.user_stats (
  user_id uuid primary key references auth.users(id) on delete cascade,
  played integer not null default 0,
  won integer not null default 0,
  streak integer not null default 0,
  max_streak integer not null default 0,
  daily_streak integer not null default 0 check (daily_streak >= 0),
  max_daily_streak integer not null default 0 check (max_daily_streak >= 0),
  last_played_date date,
  last_won_date date,
  streak_days date[] not null default '{}',
  best_by_length jsonb not null default '{}'::jsonb,
  best_by_difficulty jsonb not null default '{}'::jsonb,
  total_score integer not null default 0 check (total_score >= 0),
  daily_hints_date date,
  daily_hints_used integer not null default 0 check (daily_hints_used between 0 and 3),
  dist integer[] not null default array[0, 0, 0, 0, 0, 0],
  updated_at timestamptz not null default now()
);

-- 4. Daily Progress (per user, per day + length + level)
create table if not exists public.daily_progress (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  day_key text not null,
  word text not null references public.words(word) on delete cascade,
  guesses text[] not null default '{}',
  hint_locks jsonb not null default '{}'::jsonb,
  hints_used integer not null default 0 check (hints_used >= 0),
  status text not null check (status in ('playing', 'won', 'lost')),
  updated_at timestamptz not null default now(),
  unique (user_id, day_key)
);

create index if not exists idx_daily_progress_word on public.daily_progress (word);

-- 5. Learned Word Journal
create table if not exists public.journal_entries (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  word text not null references public.words(word) on delete cascade,
  won boolean not null default true,
  needs_revision boolean not null default false,
  revised_at timestamptz,
  learned_at date not null default current_date,
  updated_at timestamptz not null default now(),
  unique (user_id, word)
);

create index if not exists idx_journal_entries_word on public.journal_entries (word);
create index if not exists idx_journal_entries_user_updated on public.journal_entries (user_id, updated_at desc);
create index if not exists idx_journal_entries_user_revision on public.journal_entries (user_id, needs_revision) where needs_revision = true;

-- 6. User UI & Gameplay Settings (theme, sound, preferred mode & length)
create table if not exists public.user_settings (
  user_id uuid primary key references auth.users(id) on delete cascade,
  theme text not null default 'light' check (theme in ('light', 'dark')),
  sound boolean not null default true,
  preferred_mode text not null default 'daily' check (preferred_mode in ('daily', 'practice')),
  preferred_length text not null default '5' check (preferred_length in ('2', '3', '4', '5', 'other')),
  preferred_difficulty text not null default 'easy' check (preferred_difficulty in ('easy', 'hard')),
  email_reminders boolean not null default true,
  reminder_time text not null default '20:00' check (reminder_time ~ '^\d{2}:\d{2}$'),
  last_reminder_sent_date date,
  updated_at timestamptz not null default now()
);

-- 7. Completed Game Sessions (both Daily & Practice rounds)
create table if not exists public.game_sessions (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  word text not null references public.words(word) on delete cascade,
  mode text not null check (mode in ('daily', 'practice')),
  length_option text not null check (length_option in ('2', '3', '4', '5', 'other')),
  level text not null check (level in ('beginner', 'intermediate', 'advanced', 'professional')),
  guesses text[] not null default '{}',
  tries_used integer not null check (tries_used between 1 and 6),
  hints_used integer not null default 0 check (hints_used >= 0),
  difficulty text not null default 'easy' check (difficulty in ('easy', 'hard')),
  score integer not null default 0 check (score >= 0),
  status text not null check (status in ('won', 'lost')),
  played_at timestamptz not null default now()
);

create index if not exists idx_game_sessions_user_played on public.game_sessions (user_id, played_at desc);
create index if not exists idx_game_sessions_word on public.game_sessions (word);

-- 8. 2-Way Hint Usage Events (Place Orange Letter / Reveal New Character)
create table if not exists public.hint_events (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  word text not null references public.words(word) on delete cascade,
  mode text not null check (mode in ('daily', 'practice')),
  hint_type text not null check (hint_type in ('orange', 'new')),
  letter char(1) not null,
  position integer not null check (position >= 0),
  created_at timestamptz not null default now()
);

create index if not exists idx_hint_events_user_created on public.hint_events (user_id, created_at desc);
create index if not exists idx_hint_events_word on public.hint_events (word);

-- ============================================================================
-- Automatic Profile + Stats + Settings Creation on New Supabase Auth Sign Up
-- ============================================================================
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
declare
  v_name text;
  v_provider text;
  v_avatar text;
begin
  v_name := coalesce(
    nullif(trim(new.raw_user_meta_data->>'name'), ''),
    nullif(trim(new.raw_user_meta_data->>'full_name'), ''),
    nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
    'Learner'
  );
  if char_length(v_name) < 2 then
    v_name := 'Learner';
  elsif char_length(v_name) > 60 then
    v_name := left(v_name, 60);
  end if;

  v_provider := case
    when coalesce(new.raw_app_meta_data->>'provider', '') = 'google' then 'google'
    else 'email'
  end;

  v_avatar := nullif(trim(coalesce(
    new.raw_user_meta_data->>'avatar_url',
    new.raw_user_meta_data->>'picture',
    ''
  )), '');

  insert into public.profiles (id, name, email, auth_provider, avatar_url)
  values (new.id, v_name, new.email, v_provider, v_avatar)
  on conflict (id) do update
    set email = coalesce(excluded.email, public.profiles.email),
        auth_provider = excluded.auth_provider,
        avatar_url = coalesce(excluded.avatar_url, public.profiles.avatar_url),
        updated_at = now();

  insert into public.user_stats (user_id)
  values (new.id)
  on conflict (user_id) do nothing;

  insert into public.user_settings (user_id)
  values (new.id)
  on conflict (user_id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

revoke execute on function public.handle_new_user() from public, anon, authenticated;

-- ============================================================================
-- Row Level Security (RLS) Policies
-- ============================================================================
alter table public.profiles enable row level security;
alter table public.words enable row level security;
alter table public.user_stats enable row level security;
alter table public.daily_progress enable row level security;
alter table public.journal_entries enable row level security;
alter table public.user_settings enable row level security;
alter table public.game_sessions enable row level security;
alter table public.hint_events enable row level security;

-- Words: readable by everyone (logged in or guest)
drop policy if exists "Words are publicly readable" on public.words;
create policy "Words are publicly readable"
  on public.words for select
  to anon, authenticated
  using (true);

-- Profiles: users manage only their own row
drop policy if exists "Users read own profile" on public.profiles;
create policy "Users read own profile"
  on public.profiles for select
  to authenticated
  using ((select auth.uid()) = id);

drop policy if exists "Users insert own profile" on public.profiles;
create policy "Users insert own profile"
  on public.profiles for insert
  to authenticated
  with check ((select auth.uid()) = id);

drop policy if exists "Users update own profile" on public.profiles;
create policy "Users update own profile"
  on public.profiles for update
  to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- Stats: users manage only their own stats
drop policy if exists "Users read own stats" on public.user_stats;
create policy "Users read own stats"
  on public.user_stats for select
  to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users upsert own stats" on public.user_stats;
create policy "Users upsert own stats"
  on public.user_stats for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users update own stats" on public.user_stats;
create policy "Users update own stats"
  on public.user_stats for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Daily Progress: users manage only their own progress
drop policy if exists "Users read own daily progress" on public.daily_progress;
create policy "Users read own daily progress"
  on public.daily_progress for select
  to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users insert own daily progress" on public.daily_progress;
create policy "Users insert own daily progress"
  on public.daily_progress for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users update own daily progress" on public.daily_progress;
create policy "Users update own daily progress"
  on public.daily_progress for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Journal: users manage only their own journal entries
drop policy if exists "Users read own journal" on public.journal_entries;
create policy "Users read own journal"
  on public.journal_entries for select
  to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users insert own journal" on public.journal_entries;
create policy "Users insert own journal"
  on public.journal_entries for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users update own journal" on public.journal_entries;
create policy "Users update own journal"
  on public.journal_entries for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Settings: users manage only their own UI/gameplay settings
drop policy if exists "Users read own settings" on public.user_settings;
create policy "Users read own settings"
  on public.user_settings for select
  to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users insert own settings" on public.user_settings;
create policy "Users insert own settings"
  on public.user_settings for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users update own settings" on public.user_settings;
create policy "Users update own settings"
  on public.user_settings for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Game Sessions: users read and insert their own completed rounds
drop policy if exists "Users read own game sessions" on public.game_sessions;
create policy "Users read own game sessions"
  on public.game_sessions for select
  to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users insert own game sessions" on public.game_sessions;
create policy "Users insert own game sessions"
  on public.game_sessions for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

-- Hint Events: users read and insert their own hint events
drop policy if exists "Users read own hint events" on public.hint_events;
create policy "Users read own hint events"
  on public.hint_events for select
  to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users insert own hint events" on public.hint_events;
create policy "Users insert own hint events"
  on public.hint_events for insert
  to authenticated
  with check ((select auth.uid()) = user_id);
