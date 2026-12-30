# ZimBrain Supabase security

## Database objects

- `public.users` contains public leaderboard fields only: user ID, username, creation date, points, and sanitized quiz history.
- `public.users` has RLS enabled and forced. Public reads are limited to those public fields. Clients have no direct UPDATE or INSERT permission.
- `public.leaderboard` is a security-invoker view over the public fields. It does not expose email addresses or answer keys.
- Auth user insert/update triggers create profiles and synchronize usernames.
- `private.quiz_attempts` stores quiz answer keys and is not exposed to anon or authenticated clients. Only the server role can access it through restricted database functions.

## Quiz scoring

The Flutter app starts quizzes through the authenticated `start-quiz` Edge Function. The function fetches questions, stores the answer key privately, and returns answer choices without the correct-answer field.

The app submits only selected answers through `submit-quiz`. The server compares them with the private answer key, calculates the score, updates points, and appends sanitized quiz history in one database transaction. A quiz attempt is scored once; retries return the stored result without awarding points twice. Unsubmitted attempts expire after two hours, and quiz creation is rate-limited per account.

Never add the Supabase service-role key to Flutter code or client-side environment files.

## GitHub Pages deployment

The Pages workflow generates the ignored Envied output at build time. Add the repository Actions secret `SUPABASE_ANON_KEY` with the project's publishable/anon key. The workflow writes it to a temporary `.env` file, runs the Envied generator, and builds the web app. The secret and generated environment file are not committed.
