-- Make the leaderboard view obey caller RLS and expose only public profile data.
drop policy if exists "Users can read their own profile" on public.users;
drop policy if exists "Public can read leaderboard profiles" on public.users;
create policy "Public can read leaderboard profiles"
  on public.users for select to anon, authenticated
  using (true);

grant select (user_id, username, created_at, points, quizzes)
  on table public.users to anon, authenticated;

create or replace view public.leaderboard
with (security_barrier = true, security_invoker = true)
as
select user_id, username, created_at, points, quizzes
from public.users;

drop policy if exists "Service role manages quiz attempts" on private.quiz_attempts;
create policy "Service role manages quiz attempts"
  on private.quiz_attempts for all to service_role
  using (true)
  with check (true);

create index if not exists quiz_attempts_user_id_idx
  on private.quiz_attempts (user_id);

comment on table public.users is
  'Public leaderboard profile data only. Store private account data in a separate non-exposed table.';