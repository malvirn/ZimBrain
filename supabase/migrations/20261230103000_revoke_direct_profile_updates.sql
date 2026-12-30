drop policy if exists "Users can update their own username" on public.users;
revoke update on table public.users from anon, authenticated;