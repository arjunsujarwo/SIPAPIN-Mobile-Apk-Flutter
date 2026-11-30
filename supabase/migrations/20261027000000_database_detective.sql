begin;

-- Database Detective evaluates ONLY bounded JSON datasets. Submitted SQL is
-- parsed as data; it is never passed to EXECUTE or a PostgreSQL query planner.
create table if not exists public.arena_game_missions (
  id uuid primary key default gen_random_uuid(),
  category text not null default 'database' check (category = 'database'),
  game_type text not null default 'sql_query' check (game_type = 'sql_query'),
  title text not null check (char_length(btrim(title)) between 3 and 120),
  description text not null default '' check (char_length(description) <= 2000),
  objective text not null check (char_length(btrim(objective)) between 3 and 2000),
  difficulty text not null default 'beginner' check (difficulty in ('beginner','intermediate','advanced')),
  curriculum_order integer not null check (curriculum_order between 1 and 9999),
  xp_reward integer not null default 20 check (xp_reward between 0 and 1000),
  configuration jsonb not null,
  is_published boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(category, game_type, curriculum_order)
);

create table if not exists public.arena_game_progress (
  user_id uuid not null references public.profiles(id) on delete cascade,
  mission_id uuid not null references public.arena_game_missions(id) on delete cascade,
  completed boolean not null default false,
  score integer not null default 0 check (score between 0 and 100),
  stars integer not null default 0 check (stars between 0 and 3),
  attempts integer not null default 1 check (attempts between 1 and 1000000000),
  xp_awarded integer not null default 0 check (xp_awarded between 0 and 1000),
  best_result jsonb not null default '{}'::jsonb,
  last_result jsonb not null default '{}'::jsonb,
  completed_at timestamptz,
  updated_at timestamptz not null default now(),
  primary key (user_id, mission_id)
);
alter table public.arena_game_progress add column if not exists last_result jsonb not null default '{}'::jsonb;
create index if not exists arena_game_progress_mission_idx on public.arena_game_progress(mission_id);

create or replace function public.database_validate_rows(p_rows jsonb, p_columns jsonb)
returns void language plpgsql immutable set search_path = '' as $$
declare item jsonb; cell record;
begin
  if jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows) > 200 then
    raise exception 'Dataset rows harus array dengan maksimal 200 baris.' using errcode='22023';
  end if;
  for item in select value from jsonb_array_elements(p_rows) loop
    if jsonb_typeof(item) is distinct from 'object' then
      raise exception 'Setiap baris harus object.' using errcode='22023';
    end if;
    if (select count(*) from jsonb_object_keys(item)) <> jsonb_array_length(p_columns) then
      raise exception 'Kolom setiap baris harus sesuai dataset.' using errcode='22023';
    end if;
    for cell in select key,value from jsonb_each(item) loop
      if not (p_columns ? cell.key) or jsonb_typeof(cell.value) not in ('null','string','number','boolean') then
        raise exception 'Nilai sel harus scalar dan nama kolom harus sesuai.' using errcode='22023';
      end if;
      if (jsonb_typeof(cell.value)='string' and char_length(cell.value #>> '{}') > 500)
        or (jsonb_typeof(cell.value)='number' and (char_length(cell.value::text)>64 or abs((cell.value::text)::numeric)>1000000000000)) then
        raise exception 'Nilai sel melewati batas dataset.' using errcode='22023';
      end if;
    end loop;
  end loop;
end; $$;

create or replace function public.database_validate_mission()
returns trigger language plpgsql set search_path = '' as $$
declare config jsonb := new.configuration; item jsonb; col jsonb; expected jsonb;
  names text[] := '{}'; cols text[]; total_rows integer := 0; matched boolean := false;
begin
  if jsonb_typeof(config) is distinct from 'object' or octet_length(config::text)>200000
    or jsonb_typeof(config->'tables') is distinct from 'array'
    or jsonb_typeof(config->'expected_result') is distinct from 'object'
    or jsonb_typeof(config->'allowed_concepts') is distinct from 'array'
    or jsonb_typeof(config->'hints') is distinct from 'array' then
    raise exception 'Configuration harus berisi tables, expected_result, allowed_concepts, dan hints yang valid.' using errcode='22023';
  end if;
  if jsonb_array_length(config->'tables')>5 or (new.is_published and jsonb_array_length(config->'tables')=0) then
    raise exception 'Misi terbit membutuhkan 1 sampai 5 tabel.' using errcode='22023';
  end if;
  if jsonb_array_length(config->'allowed_concepts') not between 1 and 3
    or not ((config->'allowed_concepts') ? 'SELECT')
    or exists (select 1 from jsonb_array_elements(config->'allowed_concepts') x where jsonb_typeof(x)<>'string' or x #>> '{}' not in ('SELECT','WHERE','ORDER BY'))
    or (select count(distinct x) from jsonb_array_elements(config->'allowed_concepts') x) <> jsonb_array_length(config->'allowed_concepts') then
    raise exception 'Konsep SQL hanya SELECT, WHERE, ORDER BY tanpa duplikat.' using errcode='22023';
  end if;
  if jsonb_array_length(config->'hints')>10 or exists (select 1 from jsonb_array_elements(config->'hints') x where jsonb_typeof(x)<>'string' or char_length(x #>> '{}')>500) then
    raise exception 'Hints maksimal 10 teks dengan panjang 500 karakter.' using errcode='22023';
  end if;
  for item in select value from jsonb_array_elements(config->'tables') loop
    if jsonb_typeof(item) is distinct from 'object' or jsonb_typeof(item->'name') is distinct from 'string'
      or (item->>'name') !~ '^[A-Za-z_][A-Za-z0-9_]{0,62}$'
      or lower(item->>'name')=any(names) or jsonb_typeof(item->'columns') is distinct from 'array' then
      raise exception 'Nama tabel harus identifier unik dan columns harus array.' using errcode='22023';
    end if;
    names := array_append(names,lower(item->>'name')); cols := '{}';
    if jsonb_array_length(item->'columns')>20 or (new.is_published and jsonb_array_length(item->'columns')=0) then
      raise exception 'Tabel terbit membutuhkan 1 sampai 20 kolom.' using errcode='22023';
    end if;
    for col in select value from jsonb_array_elements(item->'columns') loop
      if jsonb_typeof(col) is distinct from 'string' or (col #>> '{}') !~ '^[A-Za-z_][A-Za-z0-9_]{0,62}$' or (col #>> '{}')=any(cols) then
        raise exception 'Nama kolom harus identifier unik.' using errcode='22023';
      end if;
      cols := array_append(cols,col #>> '{}');
    end loop;
    perform public.database_validate_rows(item->'rows',item->'columns');
    total_rows := total_rows + jsonb_array_length(item->'rows');
    if total_rows>500 then raise exception 'Total dataset maksimal 500 baris.' using errcode='22023'; end if;
  end loop;
  expected := config->'expected_result'; cols := '{}';
  if jsonb_typeof(expected->'columns') is distinct from 'array' or jsonb_array_length(expected->'columns')>20
    or (new.is_published and jsonb_array_length(expected->'columns')=0)
    or jsonb_typeof(expected->'order_matters') is distinct from 'boolean' then
    raise exception 'Expected result membutuhkan columns dan order_matters yang valid.' using errcode='22023';
  end if;
  for col in select value from jsonb_array_elements(expected->'columns') loop
    if jsonb_typeof(col) is distinct from 'string' or (col #>> '{}') !~ '^[A-Za-z_][A-Za-z0-9_]{0,62}$' or (col #>> '{}')=any(cols) then
      raise exception 'Expected columns harus identifier unik.' using errcode='22023';
    end if;
    cols := array_append(cols,col #>> '{}');
  end loop;
  perform public.database_validate_rows(expected->'rows',expected->'columns');
  if new.is_published then
    for item in select value from jsonb_array_elements(config->'tables') loop
      if (item->'columns') @> (expected->'columns') then matched := true; end if;
    end loop;
    if not matched then raise exception 'Expected columns harus berasal dari satu tabel dataset.' using errcode='22023'; end if;
  end if;
  new.title := btrim(new.title); new.objective := btrim(new.objective); new.updated_at := now();
  return new;
end; $$;
drop trigger if exists database_validate_mission on public.arena_game_missions;
create trigger database_validate_mission before insert or update on public.arena_game_missions
  for each row execute function public.database_validate_mission();

-- Match Dart: NULL sorts first, numbers compare numerically, all other pairs
-- compare their lower-case string representation. Equality remains typed.
create or replace function public.database_compare(p_left jsonb,p_right jsonb)
returns integer language plpgsql immutable set search_path = '' as $$
declare left_text text; right_text text; left_number numeric; right_number numeric;
begin
  if p_left is null or p_left='null'::jsonb then
    if p_right is null or p_right='null'::jsonb then return 0; end if; return -1;
  end if;
  if p_right is null or p_right='null'::jsonb then return 1; end if;
  if jsonb_typeof(p_left)='number' and jsonb_typeof(p_right)='number' then
    left_number := (p_left::text)::numeric; right_number := (p_right::text)::numeric;
    return case when left_number<right_number then -1 when left_number>right_number then 1 else 0 end;
  end if;
  left_text := lower(p_left #>> '{}'); right_text := lower(p_right #>> '{}');
  return case when left_text collate "C" < right_text collate "C" then -1 when left_text collate "C" > right_text collate "C" then 1 else 0 end;
end; $$;

create or replace function public.database_query_result(p_configuration jsonb,p_query text)
returns jsonb language plpgsql immutable set search_path = '' as $$
declare query text; parts text[]; order_parts text[]; condition text[]; dataset jsonb; columns jsonb := '[]';
  col text; where_col text; operator text; raw_value text; wanted jsonb; item jsonb; projected jsonb;
  rows jsonb[] := '{}'; sorted jsonb[] := '{}'; result_rows jsonb := '[]';
  keep boolean; comparison integer; i integer; j integer; descending boolean;
begin
  if p_query is null or char_length(p_query) not between 1 and 4000 then
    raise exception 'Query harus berisi 1 sampai 4000 karakter.' using errcode='22023';
  end if;
  query := btrim(p_query);
  if right(query,1)=';' then query := left(query,char_length(query)-1); end if;
  query := btrim(regexp_replace(query,'[[:space:]]+',' ','g'));
  if query ~ ';|--|/\*|\*/' or query ~* '\m(INSERT|UPDATE|DELETE|DROP|ALTER|TRUNCATE|CREATE|GRANT|REVOKE)\M' then
    raise exception 'SQL sandbox hanya mengizinkan satu SELECT.' using errcode='22023';
  end if;
  -- PostgreSQL regex greediness differs from Dart: a single optional suffix
  -- lets WHERE consume ORDER BY. Strip only a complete, anchored suffix first.
  order_parts := regexp_match(query,'([[:space:]]+ORDER[[:space:]]+BY[[:space:]]+([A-Za-z_][A-Za-z0-9_]*)(?:[[:space:]]+(ASC|DESC))?)$','i');
  if order_parts is not null then
    query := left(query,char_length(query)-char_length(order_parts[1]));
  end if;
  parts := regexp_match(query,'^SELECT[[:space:]]+(.+?)[[:space:]]+FROM[[:space:]]+([A-Za-z_][A-Za-z0-9_]*)(?:[[:space:]]+WHERE[[:space:]]+(.+))?$','i');
  if parts is null then raise exception 'Sintaks SQL tidak didukung: SELECT, satu WHERE, dan satu ORDER BY.' using errcode='22023'; end if;
  parts[4] := order_parts[2]; parts[5] := order_parts[3];
  select value into dataset from jsonb_array_elements(p_configuration->'tables') where lower(value->>'name')=lower(parts[2]);
  if dataset is null then raise exception 'Tabel tidak ditemukan di dataset misi.' using errcode='22023'; end if;
  if btrim(parts[1])='*' then columns := dataset->'columns';
  else
    foreach col in array string_to_array(parts[1],',') loop
      col := btrim(col);
      if col !~ '^[A-Za-z_][A-Za-z0-9_]*$' or not ((dataset->'columns') ? col) then
        raise exception 'Kolom SELECT tidak didukung atau tidak ditemukan.' using errcode='22023';
      end if;
      columns := columns || to_jsonb(col);
    end loop;
  end if;
  if parts[3] is not null then
    condition := regexp_match(parts[3],'^([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*(=|!=|<>|>=|<=|>|<)[[:space:]]*(.+)$','i');
    if condition is null or not ((dataset->'columns') ? condition[1]) then
      raise exception 'WHERE membutuhkan satu kolom dataset dan satu kondisi sederhana.' using errcode='22023';
    end if;
    where_col := condition[1]; operator := condition[2]; raw_value := btrim(condition[3]);
    if (left(raw_value,1)='''' and right(raw_value,1)='''' and char_length(raw_value)>=2)
      or (left(raw_value,1)='"' and right(raw_value,1)='"' and char_length(raw_value)>=2) then
      wanted := to_jsonb(substring(raw_value from 2 for char_length(raw_value)-2));
    elsif upper(raw_value)='NULL' then wanted := 'null'::jsonb;
    elsif raw_value ~ '^[+-]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?$' and char_length(raw_value)<=64 then
      wanted := to_jsonb(raw_value::numeric);
    else raise exception 'Nilai WHERE harus teks berkutip, angka, atau NULL.' using errcode='22023'; end if;
  end if;
  if parts[4] is not null and not ((dataset->'columns') ? parts[4]) then
    raise exception 'Kolom ORDER BY tidak ditemukan.' using errcode='22023';
  end if;
  for item in select value from jsonb_array_elements(dataset->'rows') loop
    keep := true;
    if where_col is not null then
      comparison := public.database_compare(item->where_col,wanted);
      keep := case operator when '=' then item->where_col=wanted when '!=' then item->where_col<>wanted
        when '<>' then item->where_col<>wanted when '>' then comparison>0 when '<' then comparison<0
        when '>=' then comparison>=0 when '<=' then comparison<=0 else false end;
    end if;
    if keep then rows := array_append(rows,item); end if;
  end loop;
  -- Stable insertion sort over at most 200 JSON rows, never user SQL.
  if parts[4] is not null then
    descending := upper(coalesce(parts[5],''))='DESC';
    for i in 1..cardinality(rows) loop
      j := cardinality(sorted);
      sorted := array_append(sorted,rows[i]);
      while j>0 loop
        comparison := public.database_compare(sorted[j]->parts[4],rows[i]->parts[4]);
        exit when (not descending and comparison<=0) or (descending and comparison>=0);
        sorted[j+1] := sorted[j]; j := j-1;
      end loop;
      sorted[j+1] := rows[i];
    end loop;
    rows := sorted;
  end if;
  foreach item in array rows loop
    projected := '{}';
    for col in select jsonb_array_elements_text(columns) loop
      projected := projected || jsonb_build_object(col,coalesce(item->col,'null'::jsonb));
    end loop;
    result_rows := result_rows || jsonb_build_array(projected);
  end loop;
  return jsonb_build_object('columns',columns,'rows',result_rows);
end; $$;

create or replace function public.database_rows_match(p_actual jsonb,p_expected jsonb,p_columns jsonb,p_ordered boolean)
returns boolean language plpgsql immutable set search_path = '' as $$
declare remaining jsonb := p_expected; actual jsonb; normalized jsonb; col text; i integer; found_at integer;
begin
  if jsonb_array_length(p_actual)<>jsonb_array_length(p_expected) then return false; end if;
  for actual in select value from jsonb_array_elements(p_actual) loop
    normalized := '{}';
    for col in select jsonb_array_elements_text(p_columns) loop
      normalized := normalized || jsonb_build_object(col,coalesce(actual->col,'null'::jsonb));
    end loop;
    found_at := null;
    for i in 0..jsonb_array_length(remaining)-1 loop
      if remaining->i=normalized then found_at := i; exit; end if;
      if p_ordered then return false; end if;
    end loop;
    if found_at is null then return false; end if;
    remaining := remaining-found_at;
  end loop;
  return jsonb_array_length(remaining)=0;
end; $$;

alter table public.arena_game_missions enable row level security;
alter table public.arena_game_progress enable row level security;
-- Replace only the known manually deployed policies. Permissive policies are
-- combined with OR, so keeping these would bypass the active-account checks.
drop policy if exists arena_game_missions_admin_delete on public.arena_game_missions;
drop policy if exists arena_game_missions_admin_insert on public.arena_game_missions;
drop policy if exists arena_game_missions_admin_select on public.arena_game_missions;
drop policy if exists arena_game_missions_admin_update on public.arena_game_missions;
drop policy if exists arena_game_missions_read_published on public.arena_game_missions;
drop policy if exists arena_game_progress_read_own on public.arena_game_progress;
drop policy if exists database_missions_read on public.arena_game_missions;
create policy database_missions_read on public.arena_game_missions for select to authenticated
  using (public.arena_is_admin() or (is_published and public.arena_is_student()));
drop policy if exists database_missions_admin on public.arena_game_missions;
create policy database_missions_admin on public.arena_game_missions for all to authenticated
  using (public.arena_is_admin()) with check (public.arena_is_admin());
drop policy if exists database_progress_read on public.arena_game_progress;
create policy database_progress_read on public.arena_game_progress for select to authenticated
  using (public.arena_is_admin() or (user_id=auth.uid() and public.arena_is_student()));

-- Legacy client claims are accepted for wire compatibility, never for grading.
create or replace function public.submit_database_progress(
  p_mission_id uuid,p_completed boolean,p_score integer,p_stars integer,p_xp_awarded integer,p_best_result jsonb default '{}'::jsonb
) returns setof public.arena_game_progress language plpgsql security definer set search_path = '' as $$
declare player uuid := auth.uid(); mission public.arena_game_missions%rowtype; result jsonb;
  correct boolean; columns_correct boolean; rows_correct boolean; earned_score integer; earned_stars integer;
  player_role text; player_status text; feedback text; last_result jsonb;
begin
  -- Serialize all submissions for this player; reward and first completion stay atomic.
  select role,account_status into player_role,player_status from public.profiles where id=player for update;
  if player is null or player_role is distinct from 'user' or player_status is distinct from 'active' then
    raise exception 'Hanya mahasiswa aktif yang dapat mengirim query.' using errcode='42501';
  end if;
  select * into mission from public.arena_game_missions
    where id=p_mission_id and category='database' and game_type='sql_query' and is_published for share;
  if not found then raise exception 'Misi tidak tersedia atau belum dipublikasikan.' using errcode='22023'; end if;
  if jsonb_typeof(p_best_result) is distinct from 'object' or jsonb_typeof(p_best_result->'query') is distinct from 'string' then
    raise exception 'Kirim query asli untuk diperiksa server.' using errcode='22023';
  end if;
  result := public.database_query_result(mission.configuration,p_best_result->>'query');
  columns_correct := result->'columns'=mission.configuration->'expected_result'->'columns';
  rows_correct := public.database_rows_match(result->'rows',mission.configuration->'expected_result'->'rows',
    mission.configuration->'expected_result'->'columns',(mission.configuration->'expected_result'->>'order_matters')::boolean);
  correct := columns_correct and rows_correct;
  earned_score := (case when columns_correct then 30 else 0 end)+(case when rows_correct then 50 else 0 end)+(case when correct then 20 else 0 end);
  earned_stars := case when correct then 3 else 0 end;
  feedback := case when correct then 'Query menghasilkan data yang sesuai dengan kebutuhan misi.'
    when columns_correct then 'Kolom sudah benar, tetapi data atau urutan hasil belum sesuai.'
    else 'Kolom hasil belum sesuai dengan kebutuhan misi.' end;
  last_result := result || jsonb_build_object('correct',correct,'score',earned_score,'stars',earned_stars,'feedback',feedback);
  insert into public.arena_game_progress as existing
    (user_id,mission_id,completed,score,stars,attempts,xp_awarded,best_result,last_result,completed_at)
    values (player,mission.id,correct,earned_score,earned_stars,1,case when correct then mission.xp_reward else 0 end,
      result || jsonb_build_object('query',p_best_result->>'query'),last_result,case when correct then now() else null end)
    on conflict (user_id,mission_id) do update set
      completed=existing.completed or excluded.completed,
      score=greatest(existing.score,excluded.score), stars=greatest(existing.stars,excluded.stars),
      attempts=least(existing.attempts+1,1000000000),
      xp_awarded=case when not existing.completed and excluded.completed then excluded.xp_awarded else existing.xp_awarded end,
      best_result=case when excluded.score>existing.score then excluded.best_result else existing.best_result end,
      last_result=excluded.last_result,
      completed_at=coalesce(existing.completed_at,excluded.completed_at),updated_at=now();
  return query select * from public.arena_game_progress where user_id=player and mission_id=mission.id;
end; $$;

revoke all on public.arena_game_missions,public.arena_game_progress from public,anon,authenticated;
grant select,insert,update,delete on public.arena_game_missions to authenticated;
grant select on public.arena_game_progress to authenticated;
grant all on public.arena_game_missions,public.arena_game_progress to service_role;
revoke all on function public.database_validate_rows(jsonb,jsonb),public.database_validate_mission(),
  public.database_compare(jsonb,jsonb),public.database_query_result(jsonb,text),
  public.database_rows_match(jsonb,jsonb,jsonb,boolean),
  public.submit_database_progress(uuid,boolean,integer,integer,integer,jsonb) from public,anon,authenticated;
-- Trigger validation is invoker-safe and needs these pure bounded helpers.
grant execute on function public.database_validate_rows(jsonb,jsonb) to authenticated;
grant execute on function public.submit_database_progress(uuid,boolean,integer,integer,integer,jsonb) to authenticated;

with seed(id,title,objective,number,reward,concepts,expected,ordered) as (values
  ('d2700000-0000-4000-8000-000000000001','Kenali data mahasiswa','Tampilkan kolom nama dari tabel mahasiswa.',1,20,'["SELECT"]'::jsonb,
    '[{"nama":"Ayu"},{"nama":"Bima"},{"nama":"Citra"}]'::jsonb,false),
  ('d2700000-0000-4000-8000-000000000002','Temukan nilai unggul','Tampilkan nama mahasiswa dengan nilai minimal 80.',2,30,'["SELECT","WHERE"]'::jsonb,
    '[{"nama":"Ayu"},{"nama":"Citra"}]'::jsonb,false),
  ('d2700000-0000-4000-8000-000000000003','Urutkan prestasi','Tampilkan nama dan nilai, urutkan nilai tertinggi lebih dahulu.',3,40,'["SELECT","ORDER BY"]'::jsonb,
    '[{"nama":"Citra","nilai":95},{"nama":"Ayu","nilai":85},{"nama":"Bima","nilai":70}]'::jsonb,true)
), offset_order as (select coalesce(max(curriculum_order),0) as n from public.arena_game_missions)
insert into public.arena_game_missions(id,category,game_type,title,description,objective,curriculum_order,xp_reward,is_published,configuration)
select seed.id::uuid,'database','sql_query',seed.title,'Latihan SQL aman pada dataset simulasi, terpisah dari data aplikasi.',seed.objective,seed.number+offset_order.n,seed.reward,true,
  jsonb_build_object('tables','[{"name":"mahasiswa","columns":["nama","nilai"],"rows":[{"nama":"Ayu","nilai":85},{"nama":"Bima","nilai":70},{"nama":"Citra","nilai":95}]}]'::jsonb,
    'expected_result',jsonb_build_object('columns',case when seed.number=3 then '["nama","nilai"]'::jsonb else '["nama"]'::jsonb end,
      'rows',seed.expected,'order_matters',seed.ordered),'allowed_concepts',seed.concepts,'hints',jsonb_build_array('Gunakan nama kolom dan tabel yang tersedia pada dataset.'))
from seed cross join offset_order
where not exists (select 1 from public.arena_game_missions existing where existing.id=seed.id::uuid)
on conflict(id) do nothing;

notify pgrst, 'reload schema';
commit;
