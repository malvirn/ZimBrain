-- ZimBrain database security baseline.
-- User profile rows are private by default. Public leaderboard data is exposed
-- through an explicit, column-limited view. Quiz scores are written only by
-- the server-side submission function.

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
grant usage on schema private to service_role;

create table if not exists public.users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  username text not null check (char_length(btrim(username)) between 1 and 32),
  created_at timestamptz not null default now(),
  points integer not null default 0 check (points >= 0),
  quizzes jsonb not null default '[]'::jsonb check (jsonb_typeof(quizzes) = 'array')
);

alter table public.users enable row level security;
alter table public.users force row level security;

drop policy if exists "Users can read their own profile" on public.users;
create policy "Users can read their own profile"
  on public.users for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users can update their own username" on public.users;
create policy "Users can update their own username"
  on public.users for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

revoke all on table public.users from anon, authenticated;
grant select (user_id, username, created_at, points, quizzes) on table public.users to authenticated;
grant update (username) on table public.users to authenticated;

create or replace function public.handle_new_auth_user()
returns trigger language plpgsql security definer set search_path = pg_catalog, public
as $$
declare profile_username text;
begin
  profile_username := coalesce(
    nullif(btrim(new.raw_user_meta_data ->> 'username'), ''),
    nullif(split_part(coalesce(new.email, 'user'), '@', 1), ''),
    'user'
  );
  insert into public.users (user_id, username)
  values (new.id, left(profile_username, 32))
  on conflict (user_id) do nothing;
  return new;
end;
$$;
revoke all on function public.handle_new_auth_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created_create_profile on auth.users;
create trigger on_auth_user_created_create_profile
  after insert on auth.users for each row execute function public.handle_new_auth_user();

create or replace function public.sync_auth_username()
returns trigger language plpgsql security definer set search_path = pg_catalog, public
as $$
declare profile_username text;
begin
  profile_username := nullif(btrim(new.raw_user_meta_data ->> 'username'), '');
  if profile_username is not null and char_length(profile_username) between 1 and 32 then
    update public.users set username = profile_username where user_id = new.id;
  end if;
  return new;
end;
$$;
revoke all on function public.sync_auth_username() from public, anon, authenticated;

drop trigger if exists on_auth_user_updated_sync_username on auth.users;
create trigger on_auth_user_updated_sync_username
  after update of raw_user_meta_data on auth.users
  for each row
  when (old.raw_user_meta_data ->> 'username' is distinct from new.raw_user_meta_data ->> 'username')
  execute function public.sync_auth_username();

insert into public.users (user_id, username)
select id, left(coalesce(
  nullif(btrim(raw_user_meta_data ->> 'username'), ''),
  nullif(split_part(coalesce(email, 'user'), '@', 1), ''),
  'user'
), 32)
from auth.users
on conflict (user_id) do nothing;

drop view if exists public.leaderboard;
create view public.leaderboard with (security_barrier = true)
as select user_id, username, created_at, points, quizzes from public.users;
grant select on public.leaderboard to anon, authenticated;

create table if not exists private.quiz_attempts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  quiz_name text not null default 'Random',
  questions jsonb not null check (jsonb_typeof(questions) = 'array'),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '2 hours'),
  submitted_at timestamptz,
  check (jsonb_array_length(questions) between 1 and 50)
);
alter table private.quiz_attempts enable row level security;
alter table private.quiz_attempts force row level security;
revoke all on table private.quiz_attempts from public, anon, authenticated;
grant select, insert, update on table private.quiz_attempts to service_role;

create or replace function public.submit_quiz_attempt(
  p_user_id uuid, p_attempt_id uuid, p_answers jsonb, p_quiz_name text default 'Random'
)
returns jsonb language plpgsql security definer
set search_path = pg_catalog, public, private
as $$
declare
  attempt_row private.quiz_attempts%rowtype;
  question_count integer;
  correct_count integer := 0;
  incorrect_count integer := 0;
  skipped_count integer := 0;
  total_points integer := 0;
  i integer;
  submitted_answer text;
  correct_answer text;
  public_questions jsonb := '[]'::jsonb;
begin
  if p_user_id is null or p_attempt_id is null or jsonb_typeof(p_answers) <> 'array' then
    raise exception 'Invalid quiz submission' using errcode = '22023';
  end if;
  select * into attempt_row from private.quiz_attempts
   where id = p_attempt_id and user_id = p_user_id
     and submitted_at is null and expires_at > now()
   for update;
  if not found then
    raise exception 'Quiz attempt is invalid, expired, or already submitted' using errcode = '22023';
  end if;
  question_count := jsonb_array_length(attempt_row.questions);
  if jsonb_array_length(p_answers) <> question_count then
    raise exception 'Answer count does not match quiz question count' using errcode = '22023';
  end if;

  for i in 0..question_count - 1 loop
    submitted_answer := nullif(p_answers ->> i, '');
    correct_answer := attempt_row.questions -> i ->> 'correct_answer';
    if submitted_answer is null then
      skipped_count := skipped_count + 1;
    elsif submitted_answer = correct_answer then
      correct_count := correct_count + 1;
      total_points := total_points + 2;
    else
      incorrect_count := incorrect_count + 1;
      total_points := total_points - 1;
    end if;
    public_questions := public_questions || jsonb_build_array(jsonb_build_object(
      'type', attempt_row.questions -> i -> 'type',
      'difficulty', attempt_row.questions -> i -> 'difficulty',
      'category', attempt_row.questions -> i -> 'category',
      'question', attempt_row.questions -> i -> 'question',
      'answers', attempt_row.questions -> i -> 'answers'
    ));
  end loop;

  update public.users
     set points = greatest(0, points + total_points),
         quizzes = quizzes || jsonb_build_array(jsonb_build_object(
           'name', coalesce(nullif(btrim(p_quiz_name), ''), attempt_row.quiz_name),
           'totalPoints', total_points, 'correct', correct_count,
           'incorrect', incorrect_count, 'skipped', skipped_count,
           'questions', public_questions
         )::text)
   where user_id = p_user_id;
  if not found then raise exception 'User profile does not exist' using errcode = '23503'; end if;

  update private.quiz_attempts set submitted_at = now() where id = p_attempt_id;
  return jsonb_build_object(
    'totalPoints', total_points, 'correct', correct_count,
    'incorrect', incorrect_count, 'skipped', skipped_count
  );
end;
$$;
revoke all on function public.submit_quiz_attempt(uuid, uuid, jsonb, text) from public, anon, authenticated;
grant execute on function public.submit_quiz_attempt(uuid, uuid, jsonb, text) to service_role;
