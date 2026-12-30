-- Remove unnecessary DDL privileges from public app-version readers.
revoke truncate, references, trigger on table public.app from anon, authenticated;
