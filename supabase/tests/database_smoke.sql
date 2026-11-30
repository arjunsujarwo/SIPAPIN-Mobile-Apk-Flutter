-- Read-only verification for the linked project; no player progress is written.
do $$
declare sample record; actual jsonb; count_seed integer := 0;
begin
  if not exists (select 1 from information_schema.columns
    where table_schema='public' and table_name='arena_game_progress' and column_name='last_result') then
    raise exception 'Database Detective upgrade is missing last_result';
  end if;
  if exists (select 1 from pg_policies where schemaname='public' and policyname in (
    'arena_game_missions_admin_delete','arena_game_missions_admin_insert',
    'arena_game_missions_admin_select','arena_game_missions_admin_update',
    'arena_game_missions_read_published','arena_game_progress_read_own')) then
    raise exception 'Legacy database policies still exist';
  end if;
  if has_table_privilege('authenticated','public.arena_game_progress','INSERT,UPDATE,DELETE') then
    raise exception 'Students must not write database progress directly';
  end if;
  if not has_function_privilege('authenticated',
    'public.submit_database_progress(uuid,boolean,integer,integer,integer,jsonb)','EXECUTE')
    or has_function_privilege('anon',
    'public.submit_database_progress(uuid,boolean,integer,integer,integer,jsonb)','EXECUTE') then
    raise exception 'Incorrect database submission privileges';
  end if;
  for sample in
    select m.configuration, m.is_published, q.query
    from public.arena_game_missions m join (values
      ('d2700000-0000-4000-8000-000000000001'::uuid, 'SELECT nama FROM mahasiswa;'),
      ('d2700000-0000-4000-8000-000000000002'::uuid, 'SELECT nama FROM mahasiswa WHERE nilai >= 80;'),
      ('d2700000-0000-4000-8000-000000000003'::uuid, 'SELECT nama, nilai FROM mahasiswa ORDER BY nilai DESC;')
    ) q(id,query) on q.id=m.id
  loop
    count_seed := count_seed + 1;
    actual := public.database_query_result(sample.configuration,sample.query);
    if not sample.is_published or actual->'columns' <> sample.configuration->'expected_result'->'columns'
      or not public.database_rows_match(actual->'rows',sample.configuration->'expected_result'->'rows',
        sample.configuration->'expected_result'->'columns',
        (sample.configuration->'expected_result'->>'order_matters')::boolean) then
      raise exception 'Starter SQL mission could not be solved';
    end if;
  end loop;
  if count_seed <> 3 then raise exception 'Three starter SQL missions are required'; end if;
end $$;

select jsonb_build_object(
  'status','ok',
  'database_missions',(select count(*) from public.arena_game_missions where category='database' and game_type='sql_query'),
  'published_scenario_missions',(select count(*) from public.arena_quiz_questions where is_published and category in ('uiux','analyst','security','analytics')),
  'grading','server',
  'direct_progress_writes',false
) as arena_verification;
