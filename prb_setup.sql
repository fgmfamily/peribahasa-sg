-- ============================================================
-- PERIBAHASA INTERAKTIF (prb_) - run ONCE in Supabase > SQL Editor
-- Safe to run again: it only creates things that do not exist yet.
-- Tables use the prefix prb_ so they never clash with other apps.
-- Row Level Security (RLS) is ON: each learner sees only own rows.
-- No secret key is used anywhere. Only the public anon key goes in the app.
-- Stored: first name/nickname, level, scores, answers. Nothing else.
-- ============================================================

-- 1) Learner profile (one row per learner)
create table if not exists public.prb_profiles (
  user_id        uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  display_name   text not null check (char_length(display_name) between 1 and 30),
  level          text not null default 'p4' check (level in ('p3','p4','p5','p6')),
  daily_goal     int  not null default 10 check (daily_goal between 1 and 100),
  parent_pin_hash text check (parent_pin_hash is null or char_length(parent_pin_hash) <= 128),
  created_at     timestamptz not null default now()
);

-- 2) Every attempt (one row per finished attempt, retries included)
create table if not exists public.prb_attempts (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null default auth.uid() references auth.users(id) on delete cascade,
  client_id    text not null check (char_length(client_id) between 8 and 80),
  level        text not null check (level in ('p3','p4','p5','p6')),
  mode         text not null check (char_length(mode) <= 20),
  scope        text not null default 'level' check (scope in ('level','all')),
  started_at   timestamptz not null,
  finished_at  timestamptz not null,
  total        int  not null check (total between 1 and 200),
  correct      int  not null check (correct >= 0 and correct <= total),
  score_pct    numeric(5,2) not null check (score_pct between 0 and 100),
  al           int  not null check (al between 1 and 8),
  duration_sec int  not null default 0 check (duration_sec >= 0),
  avg_ms       int  not null default 0 check (avg_ms >= 0),
  is_retry     boolean not null default false,
  retry_of     text,
  timed_out    boolean not null default false,
  details      jsonb not null default '[]'::jsonb,
  created_at   timestamptz not null default now(),
  unique (user_id, client_id)
);
create index if not exists prb_attempts_user_time on public.prb_attempts (user_id, finished_at);

-- 3) Row Level Security: a learner can only touch own rows
alter table public.prb_profiles enable row level security;
alter table public.prb_attempts enable row level security;

drop policy if exists prb_profiles_select on public.prb_profiles;
drop policy if exists prb_profiles_insert on public.prb_profiles;
drop policy if exists prb_profiles_update on public.prb_profiles;
create policy prb_profiles_select on public.prb_profiles for select to authenticated using (user_id = auth.uid());
create policy prb_profiles_insert on public.prb_profiles for insert to authenticated with check (user_id = auth.uid());
create policy prb_profiles_update on public.prb_profiles for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists prb_attempts_select on public.prb_attempts;
drop policy if exists prb_attempts_insert on public.prb_attempts;
create policy prb_attempts_select on public.prb_attempts for select to authenticated using (user_id = auth.uid());
create policy prb_attempts_insert on public.prb_attempts for insert to authenticated with check (user_id = auth.uid());
-- (no update / delete policy on attempts: records cannot be edited or erased from the app)

-- 4) Permissions: nobody who is not logged in can do anything
revoke all on public.prb_profiles from anon;
revoke all on public.prb_attempts from anon;
grant select, insert, update on public.prb_profiles to authenticated;
grant select, insert on public.prb_attempts to authenticated;
