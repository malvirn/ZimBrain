alter table private.quiz_attempts
  add column if not exists result jsonb;

create or replace function public.submit_quiz_attempt(
  p_user_id uuid,
  p_attempt_id uuid,
  p_answers jsonb,
  p_quiz_name text default 'Random'
)
returns jsonb
language plpgsql
security definer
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
  result_payload jsonb;
begin
  if p_user_id is null or p_attempt_id is null
     or jsonb_typeof(p_answers) <> 'array' then
    raise exception 'Invalid quiz submission' using errcode = '22023';
  end if;

  select *
    into attempt_row
    from private.quiz_attempts
   where id = p_attempt_id and user_id = p_user_id
   for update;

  if not found then
    raise exception 'Quiz attempt does not exist' using errcode = '22023';
  end if;

  -- A retry after a lost response returns the committed result without
  -- awarding the points a second time.
  if attempt_row.submitted_at is not null then
    if attempt_row.result is not null then
      return attempt_row.result;
    end if;
    raise exception 'Quiz attempt has already been submitted'
      using errcode = '22023';
  end if;

  if attempt_row.expires_at <= now() then
    raise exception 'Quiz attempt has expired' using errcode = '22023';
  end if;

  question_count := jsonb_array_length(attempt_row.questions);
  if jsonb_array_length(p_answers) <> question_count then
    raise exception 'Answer count does not match quiz question count'
      using errcode = '22023';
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

    public_questions := public_questions || jsonb_build_array(
      jsonb_build_object(
        'type', attempt_row.questions -> i -> 'type',
        'difficulty', attempt_row.questions -> i -> 'difficulty',
        'category', attempt_row.questions -> i -> 'category',
        'question', attempt_row.questions -> i -> 'question',
        'answers', attempt_row.questions -> i -> 'answers'
      )
    );
  end loop;

  update public.users
     set points = greatest(0, points + total_points),
         quizzes = quizzes || jsonb_build_array(
           jsonb_build_object(
             'name', coalesce(nullif(btrim(p_quiz_name), ''), attempt_row.quiz_name),
             'totalPoints', total_points,
             'correct', correct_count,
             'incorrect', incorrect_count,
             'skipped', skipped_count,
             'questions', public_questions
           )::text
         )
   where user_id = p_user_id;

  if not found then
    raise exception 'User profile does not exist' using errcode = '23503';
  end if;

  result_payload := jsonb_build_object(
    'totalPoints', total_points,
    'correct', correct_count,
    'incorrect', incorrect_count,
    'skipped', skipped_count
  );

  update private.quiz_attempts
     set submitted_at = now(),
         result = result_payload
   where id = p_attempt_id;

  return result_payload;
end;
$$;

revoke all on function public.submit_quiz_attempt(uuid, uuid, jsonb, text)
  from public, anon, authenticated;
grant execute on function public.submit_quiz_attempt(uuid, uuid, jsonb, text)
  to service_role;

drop index if exists private.quiz_attempts_user_id_idx;
create index if not exists quiz_attempts_user_created_idx
  on private.quiz_attempts (user_id, created_at desc);