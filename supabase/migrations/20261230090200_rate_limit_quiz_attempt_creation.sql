create or replace function public.create_quiz_attempt(
  p_attempt_id uuid,
  p_user_id uuid,
  p_questions jsonb,
  p_quiz_name text default 'Random'
)
returns void
language plpgsql
security definer
set search_path = pg_catalog, public, private
as $$
declare
  recent_attempt_count integer;
begin
  if p_attempt_id is null or p_user_id is null
     or jsonb_typeof(p_questions) <> 'array'
     or jsonb_array_length(p_questions) not between 1 and 50 then
    raise exception 'Invalid quiz attempt' using errcode = '22023';
  end if;

  select count(*) into recent_attempt_count
    from private.quiz_attempts
   where user_id = p_user_id
     and created_at > now() - interval '10 minutes';

  if recent_attempt_count >= 10 then
    raise exception 'Quiz start rate limit exceeded' using errcode = '22023';
  end if;

  insert into private.quiz_attempts (id, user_id, quiz_name, questions)
  values (
    p_attempt_id,
    p_user_id,
    coalesce(nullif(btrim(p_quiz_name), ''), 'Random'),
    p_questions
  );
end;
$$;

revoke all on function public.create_quiz_attempt(uuid, uuid, jsonb, text)
  from public, anon, authenticated;
grant execute on function public.create_quiz_attempt(uuid, uuid, jsonb, text)
  to service_role;