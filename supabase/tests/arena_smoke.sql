-- Linked-project smoke test. Requires an existing active student and admin.
-- All test completions are rolled back; existing player progress is unchanged.
begin;
select set_config('arena.smoke.student', (
  select id::text from public.profiles where role = 'user' and account_status = 'active' limit 1
), true);
select set_config('arena.smoke.admin', (
  select id::text from public.profiles where role = 'admin' and account_status = 'active' limit 1
), true);
select set_config('request.jwt.claim.sub', current_setting('arena.smoke.student'), true);
set local role authenticated;
do $$
declare
  first_result jsonb;
  replay_result jsonb;
begin
  if not public.arena_is_student() then raise exception 'Active student fixture required'; end if;
  if (select count(*) from public.arena_list_quiz_questions('database')) <> 3 then
    raise exception 'Expected three initial database questions';
  end if;
  if (select count(*) from public.arena_quiz_questions) <> 0 then
    raise exception 'Student can read the answer-key table';
  end if;
  first_result := public.arena_submit_mission('a2500000-0000-4000-8000-000000000001', array['forward','forward']);
  replay_result := public.arena_submit_mission('a2500000-0000-4000-8000-000000000001', array['forward','forward']);
  if not (first_result->>'correct')::boolean or not (replay_result->>'correct')::boolean
    or (replay_result->>'xp_awarded')::integer <> 0
    or first_result->>'total_xp' <> replay_result->>'total_xp' then
    raise exception 'Mission grading or idempotent XP failed';
  end if;
  first_result := public.arena_submit_quiz('a2501000-0000-4000-8000-000000000001', 1);
  replay_result := public.arena_submit_quiz('a2501000-0000-4000-8000-000000000001', 1);
  if not (first_result->>'correct')::boolean or (replay_result->>'xp_awarded')::integer <> 0
    or first_result->>'total_xp' <> replay_result->>'total_xp'
    or char_length(first_result->>'explanation') = 0 then
    raise exception 'Quiz grading, explanation or idempotent XP failed';
  end if;
  begin
    perform public.arena_admin_progress();
    raise exception 'Student can read the admin report';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.arena_quiz_progress('database', true);
    raise exception 'Student can read the topic admin report';
  exception when insufficient_privilege then null;
  end;
end;
$$;
select set_config('request.jwt.claim.sub', current_setting('arena.smoke.admin'), true);
do $$
begin
  if not public.arena_is_admin() then raise exception 'Active admin fixture required'; end if;
  perform public.arena_admin_progress();
  perform public.arena_quiz_progress('database', true);
end;
$$;
rollback;

select jsonb_build_object(
  'smoke_checks', 'passed; all test completions rolled back',
  'programming_missions', (select count(*) from public.arena_missions),
  'topic_questions', (select count(*) from public.arena_quiz_questions),
  'existing_programming_completions', (select count(*) from public.arena_progress),
  'topic_completions', (select count(*) from public.arena_quiz_completions)
) as result;
