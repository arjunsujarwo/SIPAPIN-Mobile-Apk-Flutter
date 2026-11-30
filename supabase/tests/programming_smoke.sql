-- Live Programming Lab smoke test. Existing active student/admin required.
-- Test completions and authoring updates are rolled back in the same session.
begin;
select set_config('programming.smoke.student',(
  select id::text from public.profiles where role='user' and account_status='active' limit 1
),true);
select set_config('programming.smoke.admin',(
  select id::text from public.profiles where role='admin' and account_status='active' limit 1
),true);
select set_config('request.jwt.claim.sub',current_setting('programming.smoke.student'),true);
set local role authenticated;
do $$
declare scenario record; first_result jsonb; replay jsonb; collision jsonb;
begin
  if not public.arena_is_student() then raise exception 'Active student fixture required'; end if;
  for scenario in select * from (values
    ('a2510000-0000-4000-8000-000000000001'::uuid,
      '[{"type":"forward"},{"type":"forward"},{"type":"forward"}]'::jsonb,0,3),
    ('a2510000-0000-4000-8000-000000000002'::uuid,
      '[{"type":"right"},{"type":"forward"},{"type":"forward"},{"type":"left"},{"type":"forward"},{"type":"forward"}]'::jsonb,0,6),
    ('a2510000-0000-4000-8000-000000000003'::uuid,
      '[{"type":"forward"},{"type":"forward"},{"type":"forward"},{"type":"right"},{"type":"forward"},{"type":"forward"},{"type":"forward"}]'::jsonb,3,7),
    ('a2510000-0000-4000-8000-000000000004'::uuid,
      '[{"type":"repeat","count":4,"body":[{"type":"forward"},{"type":"right"},{"type":"forward"},{"type":"left"}]}]'::jsonb,0,20),
    ('a2510000-0000-4000-8000-000000000005'::uuid,
      '[{"type":"while","condition":"items_remaining","body":[{"type":"if_else","condition":"path_ahead","body":[{"type":"forward"}],"else_body":[{"type":"right"}]}]}]'::jsonb,1,28)
  ) as cases(id,program,items,instructions)
  loop
    first_result:=public.arena_submit_program(scenario.id,scenario.program);
    replay:=public.arena_submit_program(scenario.id,scenario.program);
    if (first_result->>'correct')::boolean is distinct from true
      or (first_result->>'collected_count')::integer<>scenario.items
      or (first_result->>'instruction_count')::integer<>scenario.instructions
      or (replay->>'xp_awarded')::integer<>0
      or first_result->>'total_xp'<>replay->>'total_xp' then
      raise exception 'Gameplay/reward validation failed for %: %',scenario.id,first_result;
    end if;
    if not exists(select 1 from public.arena_progress where mission_id=scenario.id
      and solution_program=scenario.program and user_id=auth.uid()) then
      raise exception 'Successful AST not persisted';
    end if;
  end loop;
  collision:=public.arena_submit_program('a2510000-0000-4000-8000-000000000002',
    '[{"type":"forward"}]'::jsonb);
  if (collision->>'correct')::boolean or not (collision->>'hit_obstacle')::boolean then
    raise exception 'Obstacle collision was not rejected';
  end if;
  begin
    perform public.arena_run_program('{}'::jsonb,'[]'::jsonb);
    raise exception 'Private interpreter helper is exposed';
  exception when insufficient_privilege then null;
  end;
end;
$$;
select set_config('request.jwt.claim.sub',current_setting('programming.smoke.admin'),true);
do $$
begin
  if not public.arena_is_admin() then raise exception 'Active admin fixture required'; end if;
  update public.arena_missions set description=description
    where id='a2510000-0000-4000-8000-000000000004';
  if not found then raise exception 'Admin authoring update was denied'; end if;
end;
$$;
rollback;
select jsonb_build_object(
  'checks','passed; all test writes rolled back',
  'curriculum_missions',(select count(*) from public.arena_missions where programming_config ? 'curriculum_order'),
  'published_programming_missions',(select count(*) from public.arena_missions where is_published),
  'existing_completions_preserved',(select count(*) from public.arena_progress)
) as result;
