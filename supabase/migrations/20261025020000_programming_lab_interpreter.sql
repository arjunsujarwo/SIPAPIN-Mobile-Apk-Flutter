begin;

-- Extend only Programming Lab. Legacy missions and progress remain intact.
alter table public.arena_missions
  add column if not exists programming_config jsonb not null default '{}'::jsonb;
alter table public.arena_progress
  add column if not exists solution_program jsonb not null default '[]'::jsonb;
alter table public.arena_progress
  add column if not exists best_instruction_count integer;
alter table public.arena_progress drop constraint if exists arena_progress_program_valid;
alter table public.arena_progress add constraint arena_progress_program_valid
  check (jsonb_typeof(solution_program) = 'array'
    and (best_instruction_count is null or best_instruction_count between 1 and 2000));

-- Replace the old four-command and square-height checks; the trigger below
-- validates the complete versioned board, including rectangular dimensions.
do $$
declare old_check record;
begin
  for old_check in select conname from pg_constraint
    where conrelid = 'public.arena_missions'::regclass and contype = 'c'
      and (pg_get_constraintdef(oid) like '%allowed_blocks%'
        or pg_get_constraintdef(oid) like '%start_y%'
        or pg_get_constraintdef(oid) like '%goal_y%')
  loop
    execute format('alter table public.arena_missions drop constraint %I', old_check.conname);
  end loop;
end;
$$;
alter table public.arena_missions add constraint arena_program_metadata_valid check (
  char_length(btrim(title)) between 3 and 120 and char_length(description) <= 2000
  and level_number between 1 and 9999 and xp_reward between 0 and 1000
  and jsonb_typeof(programming_config) = 'object'
  and cardinality(allowed_blocks) between 1 and 8
  and allowed_blocks <@ array['forward','left','right','hello','repeat','if','if_else','while']::text[]
  and array_position(allowed_blocks, null) is null
);

create or replace function public.arena_program_defaults(p_board jsonb)
returns jsonb language sql immutable set search_path = ''
as $$
  select jsonb_build_object(
    'width',5,'height',5,'start_x',0,'start_y',0,'start_direction',0,
    'goal_x',4,'goal_y',4,'obstacles','[]'::jsonb,'collectibles','[]'::jsonb,
    'allowed_blocks',jsonb_build_array('forward','left','right','hello','repeat','if','if_else','while'),
    'required_blocks','[]'::jsonb,'max_blocks',100,'max_instructions',1000,
    'max_loop_iterations',100,'max_nesting_depth',6,'step_delay_ms',360
  ) || p_board;
$$;

-- Bounded breadth-first search over position, direction and collected-item mask.
-- This uses the same primitive-instruction lower bound as the Dart solver.
create or replace function public.arena_program_route_exists(p_board jsonb)
returns boolean language plpgsql immutable set search_path = ''
as $$
declare
  width integer := (p_board->>'width')::integer;
  height integer := (p_board->>'height')::integer;
  all_items integer := (1 << jsonb_array_length(p_board->'collectibles'))-1;
  pickup integer[] := array_fill(0,array[width*height]);
  visited boolean[] := array_fill(false,array[width*height*4*(all_items+1)]);
  queue integer[]; distances integer[] := array[0]; head integer := 1;
  state_id integer; cell integer; x integer; y integer; facing integer; mask integer;
  nx integer; ny integer; nd integer; nm integer; next_id integer; command text;
  allowed text[]; item record;
begin
  select array_agg(value) into allowed from jsonb_array_elements_text(p_board->'allowed_blocks');
  for item in select value,ordinality from jsonb_array_elements(p_board->'collectibles') with ordinality
  loop
    pickup[(item.value->>'y')::integer*width+(item.value->>'x')::integer+1] := 1 << (item.ordinality::integer-1);
  end loop;
  x := (p_board->>'start_x')::integer; y := (p_board->>'start_y')::integer;
  mask := pickup[y*width+x+1];
  state_id := ((mask*height+y)*width+x)*4+(p_board->>'start_direction')::integer;
  queue := array[state_id]; visited[state_id+1] := true;
  while head<=cardinality(queue)
  loop
    state_id := queue[head]; facing := state_id%4; cell := state_id/4;
    x := cell%width; cell := cell/width; y := cell%height; mask := cell/height;
    if x=(p_board->>'goal_x')::integer and y=(p_board->>'goal_y')::integer and mask=all_items then return true; end if;
    if distances[head] < (p_board->>'max_instructions')::integer then
      foreach command in array array['forward','left','right']
      loop
        if not (command=any(allowed)) then continue; end if;
        nx:=x; ny:=y; nd:=facing; nm:=mask;
        if command='forward' then
          nx:=x+(array[0,1,0,-1])[facing+1]; ny:=y+(array[-1,0,1,0])[facing+1];
          if nx<0 or ny<0 or nx>=width or ny>=height
            or p_board->'obstacles' @> jsonb_build_array(jsonb_build_object('x',nx,'y',ny)) then continue; end if;
          nm := mask | pickup[ny*width+nx+1];
        elsif command='left' then nd:=(facing+3)%4;
        else nd:=(facing+1)%4; end if;
        next_id:=((nm*height+ny)*width+nx)*4+nd;
        if visited[next_id+1] then continue; end if;
        if cardinality(queue)>=50000 then raise exception 'Papan melampaui batas pencarian 50000 keadaan. Kurangi kompleksitas misi.'; end if;
        visited[next_id+1]:=true;
        queue:=array_append(queue,next_id); distances:=array_append(distances,distances[head]+1);
      end loop;
    end if;
    head:=head+1;
  end loop;
  return false;
end;
$$;

create or replace function public.arena_program_validate_board(p_board jsonb,p_authoring boolean default true)
returns void language plpgsql immutable set search_path = ''
as $$
declare
  board jsonb := public.arena_program_defaults(p_board);
  key text;
  point jsonb;
  width integer;
  height integer;
  start_x integer;
  start_y integer;
  goal_x integer;
  goal_y integer;
  facing integer;
  allowed text[];
  goal_distance integer;
  point_distance integer;
  reachable boolean;
begin
  if jsonb_typeof(p_board) is distinct from 'object' then raise exception 'Konfigurasi papan harus berupa objek.'; end if;
  foreach key in array array['width','height','start_x','start_y','start_direction','goal_x','goal_y',
    'max_blocks','max_instructions','max_loop_iterations','max_nesting_depth','step_delay_ms']
  loop
    if jsonb_typeof(board->key) is distinct from 'number' or (board->>key) !~ '^[0-9]{1,5}$' then
      raise exception 'Nilai % harus berupa bilangan bulat.', key;
    end if;
  end loop;
  width := (board->>'width')::integer;
  height := (board->>'height')::integer;
  start_x := (board->>'start_x')::integer;
  start_y := (board->>'start_y')::integer;
  goal_x := (board->>'goal_x')::integer;
  goal_y := (board->>'goal_y')::integer;
  facing := (board->>'start_direction')::integer;
  if width not between 1 and 12 or height not between 1 and 12
    or start_x < 0 or start_x >= width or start_y < 0 or start_y >= height
    or goal_x < 0 or goal_x >= width or goal_y < 0 or goal_y >= height
    or facing not between 0 and 3
    or (p_authoring and (width<3 or height<3 or (start_x=goal_x and start_y=goal_y))) then
    raise exception 'Periksa ukuran papan, koordinat awal/tujuan, dan arah.';
  end if;
  if (board->>'max_blocks')::integer not between 1 and 100
    or (board->>'max_instructions')::integer not between 1 and 2000
    or (board->>'max_loop_iterations')::integer not between 1 and 200
    or (board->>'max_nesting_depth')::integer not between 1 and 8
    or (board->>'step_delay_ms')::integer not between 80 and 1000 then
    raise exception 'Batas blok, instruksi, loop, kedalaman, atau kecepatan tidak valid.';
  end if;
  foreach key in array array['obstacles','collectibles','allowed_blocks','required_blocks']
  loop
    if jsonb_typeof(board->key) is distinct from 'array' then raise exception '% harus berupa daftar.', key; end if;
  end loop;
  if jsonb_array_length(board->'collectibles') > 12 then raise exception 'Maksimal 12 benda per papan.'; end if;
  foreach key in array array['obstacles','collectibles']
  loop
    if (select count(distinct value) from jsonb_array_elements(board->key)) <> jsonb_array_length(board->key) then
      raise exception 'Koordinat % tidak boleh duplikat.', key;
    end if;
    for point in select value from jsonb_array_elements(board->key)
    loop
      if jsonb_typeof(point) is distinct from 'object'
        or jsonb_typeof(point->'x') is distinct from 'number'
        or jsonb_typeof(point->'y') is distinct from 'number'
        or (point->>'x') !~ '^[0-9]{1,2}$' or (point->>'y') !~ '^[0-9]{1,2}$' then
        raise exception 'Koordinat % harus berupa pasangan angka bulat.', key;
      end if;
      if (select count(*) from jsonb_object_keys(point)) <> 2 then
        raise exception 'Koordinat hanya boleh memuat x dan y.';
      end if;
      if (point->>'x')::integer >= width or (point->>'y')::integer >= height then
        raise exception 'Koordinat % berada di luar papan.', key;
      end if;
    end loop;
  end loop;
  if board->'obstacles' @> jsonb_build_array(jsonb_build_object('x',start_x,'y',start_y))
    or board->'obstacles' @> jsonb_build_array(jsonb_build_object('x',goal_x,'y',goal_y))
    or exists (select 1 from jsonb_array_elements(board->'collectibles') as item
      where board->'obstacles' @> jsonb_build_array(item)) then
    raise exception 'Rintangan tidak boleh menutupi awal, tujuan, atau benda.';
  end if;
  if exists (select 1 from jsonb_array_elements(board->'allowed_blocks') as block
    where jsonb_typeof(block) <> 'string' or block #>> '{}' not in
      ('forward','left','right','hello','repeat','if','if_else','while')) then
    raise exception 'Daftar blok berisi perintah tidak dikenal.';
  end if;
  select array_agg(value) into allowed from jsonb_array_elements_text(board->'allowed_blocks');
  if allowed is null or cardinality(allowed) not between 1 and 8
    or cardinality(allowed) <> (select count(distinct value) from unnest(allowed) as value)
    or (p_authoring and not ('forward' = any(allowed))) then
    raise exception 'Blok harus unik dan menyediakan perintah maju.';
  end if;
  if exists (select 1 from jsonb_array_elements(board->'required_blocks') as block
    where jsonb_typeof(block) <> 'string' or not ((block #>> '{}') = any(allowed)))
    or jsonb_array_length(board->'required_blocks') <>
      (select count(distinct value) from jsonb_array_elements_text(board->'required_blocks')) then
    raise exception 'Blok wajib harus unik dan tersedia pada palet.';
  end if;
  -- Interpreter fixtures may start at the goal or contain an unreachable goal.
  -- Only authoring must prove that a distinct mission goal can be reached.
  if not p_authoring then return; end if;
  if not (allowed && array['left','right']::text[]) then
    goal_distance := case facing when 0 then start_y-goal_y when 1 then goal_x-start_x
      when 2 then goal_y-start_y else start_x-goal_x end;
    if goal_distance <= 0 or (facing in (0,2) and goal_x <> start_x)
      or (facing in (1,3) and goal_y <> start_y) then
      raise exception 'Tujuan tidak dapat dicapai dengan blok yang dipilih.';
    end if;
    for point in select value from jsonb_array_elements(board->'collectibles')
    loop
      point_distance := case facing when 0 then start_y-(point->>'y')::integer
        when 1 then (point->>'x')::integer-start_x when 2 then (point->>'y')::integer-start_y
        else start_x-(point->>'x')::integer end;
      if point_distance < 0 or point_distance > goal_distance
        or (facing in (0,2) and (point->>'x')::integer <> start_x)
        or (facing in (1,3) and (point->>'y')::integer <> start_y) then
        raise exception 'Benda tidak dapat dikumpulkan sebelum mencapai tujuan.';
      end if;
    end loop;
  else
    with recursive walk(x,y) as (
      select start_x,start_y
      union
      select walk.x+delta.x,walk.y+delta.y from walk
        cross join (values(0,-1),(1,0),(0,1),(-1,0)) as delta(x,y)
        where walk.x+delta.x between 0 and width-1 and walk.y+delta.y between 0 and height-1
          and not (board->'obstacles' @> jsonb_build_array(jsonb_build_object('x',walk.x+delta.x,'y',walk.y+delta.y)))
    )
    select exists(select 1 from walk where x=goal_x and y=goal_y)
      and not exists(select 1 from jsonb_array_elements(board->'collectibles') as item
        where not exists(select 1 from walk where x=(item->>'x')::integer and y=(item->>'y')::integer))
      into reachable;
    if not reachable then raise exception 'Tujuan atau benda tidak dapat dicapai karena rintangan.'; end if;
  end if;
  if not public.arena_program_route_exists(board) then
    raise exception 'Tidak ada rute yang mengumpulkan semua benda dalam batas instruksi.';
  end if;
end;
$$;

create or replace function public.arena_program_board(p_mission public.arena_missions)
returns jsonb language sql immutable set search_path = ''
as $$
  select public.arena_program_defaults(jsonb_build_object(
    'width',p_mission.board_size,'height',coalesce(p_mission.programming_config->'height',to_jsonb(p_mission.board_size)),
    'start_x',p_mission.start_x,'start_y',p_mission.start_y,'start_direction',p_mission.start_direction,
    'goal_x',p_mission.goal_x,'goal_y',p_mission.goal_y,'allowed_blocks',to_jsonb(p_mission.allowed_blocks)
  ) || (p_mission.programming_config - 'width' - 'start_x' - 'start_y' - 'start_direction'
    - 'goal_x' - 'goal_y' - 'allowed_blocks'));
$$;

create or replace function public.arena_validate_mission()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if jsonb_typeof(new.programming_config) is distinct from 'object'
    or coalesce(new.programming_config->>'schema_version','1') <> '1' then
    raise exception 'Versi konfigurasi Programming Lab tidak didukung.';
  end if;
  if new.programming_config ? 'curriculum_order' and (
    (new.programming_config->>'curriculum_order') !~ '^[0-9]{1,4}$'
    or (new.programming_config->>'curriculum_order')::integer < 1) then
    raise exception 'Nomor kurikulum harus 1–9999.';
  end if;
  perform public.arena_program_validate_board(public.arena_program_board(new));
  new.title := btrim(new.title);
  new.updated_at := now();
  return new;
end;
$$;

create or replace function public.arena_validate_program_nodes(
  p_nodes jsonb, p_allowed text[], p_max_blocks integer, p_max_depth integer, p_depth integer default 1
)
returns integer language plpgsql immutable set search_path = ''
as $$
declare node jsonb; kind text; body jsonb; alternate jsonb; count_nodes integer := 0; repetition text;
begin
  if jsonb_typeof(p_nodes) is distinct from 'array' then raise exception 'Isi program harus berupa daftar blok.'; end if;
  if jsonb_array_length(p_nodes) > 0 and p_depth > p_max_depth then raise exception 'Batas kedalaman blok bersarang terlampaui.'; end if;
  for node in select value from jsonb_array_elements(p_nodes)
  loop
    kind := node->>'type';
    if jsonb_typeof(node) is distinct from 'object' or kind is null
      or kind not in ('forward','left','right','hello','repeat','if','if_else','while')
      or not (kind = any(p_allowed)) then raise exception 'Program berisi blok tidak dikenal atau tidak diizinkan.'; end if;
    if node->'id' is not null and node->'id'<>'null'::jsonb and jsonb_typeof(node->'id')<>'string'
      or node->'condition' is not null and node->'condition'<>'null'::jsonb and jsonb_typeof(node->'condition')<>'string'
      or node->'count' is not null and node->'count'<>'null'::jsonb and (
        jsonb_typeof(node->'count')<>'number' or (node->>'count') !~ '^-?[0-9]{1,9}$') then
      raise exception 'Identitas, kondisi, atau jumlah pengulangan memiliki tipe tidak valid.';
    end if;
    body := coalesce(nullif(node->'body','null'::jsonb),'[]'::jsonb);
    alternate := coalesce(nullif(node->'else_body','null'::jsonb),'[]'::jsonb);
    if jsonb_typeof(body) is distinct from 'array' or jsonb_typeof(alternate) is distinct from 'array' then
      raise exception 'Isi blok bersarang harus berupa daftar.';
    end if;
    if (kind in ('forward','left','right','hello') and jsonb_array_length(body) > 0)
      or (kind <> 'if_else' and jsonb_array_length(alternate) > 0) then
      raise exception 'Penempatan blok bersarang tidak valid.';
    end if;
    if kind = 'repeat' then
      repetition := coalesce(node->>'count','2');
      if (node->'count' is not null and node->'count' <> 'null'::jsonb and jsonb_typeof(node->'count') <> 'number')
        or repetition !~ '^[0-9]{1,2}$' or repetition::integer not between 1 and 20 then
        raise exception 'Jumlah pengulangan harus 1–20.';
      end if;
    end if;
    if kind in ('if','if_else','while') and coalesce(node->>'condition','path_ahead') not in
      ('path_ahead','path_left','path_right','goal_reached','item_here','items_remaining') then
      raise exception 'Kondisi blok tidak dikenal.';
    end if;
    count_nodes := count_nodes + 1
      + public.arena_validate_program_nodes(body,p_allowed,p_max_blocks,p_max_depth,p_depth+1)
      + public.arena_validate_program_nodes(alternate,p_allowed,p_max_blocks,p_max_depth,p_depth+1);
    if count_nodes > p_max_blocks then raise exception 'Program maksimal % blok.', p_max_blocks; end if;
  end loop;
  return count_nodes;
end;
$$;

create or replace function public.arena_program_condition(p_condition text,p_board jsonb,p_state jsonb)
returns boolean language plpgsql immutable set search_path = ''
as $$
declare facing integer := (p_state->>'direction')::integer;
  x integer := (p_state->>'x')::integer; y integer := (p_state->>'y')::integer;
begin
  if p_condition = 'items_remaining' then
    return jsonb_array_length(p_state->'collected') < jsonb_array_length(p_board->'collectibles');
  elsif p_condition = 'item_here' then
    return p_board->'collectibles' @> jsonb_build_array(jsonb_build_object('x',x,'y',y));
  elsif p_condition = 'goal_reached' then
    return x=(p_board->>'goal_x')::integer and y=(p_board->>'goal_y')::integer
      and jsonb_array_length(p_state->'collected')=jsonb_array_length(p_board->'collectibles');
  end if;
  if p_condition = 'path_left' then facing := (facing+3)%4;
  elsif p_condition = 'path_right' then facing := (facing+1)%4; end if;
  x := x+(array[0,1,0,-1])[facing+1]; y := y+(array[-1,0,1,0])[facing+1];
  return x>=0 and y>=0 and x<(p_board->>'width')::integer and y<(p_board->>'height')::integer
    and not (p_board->'obstacles' @> jsonb_build_array(jsonb_build_object('x',x,'y',y)));
end;
$$;

create or replace function public.arena_program_step(p_kind text,p_board jsonb,p_state jsonb)
returns jsonb language plpgsql immutable set search_path = ''
as $$
declare state jsonb := p_state; point jsonb;
  x integer := (state->>'x')::integer; y integer := (state->>'y')::integer;
  facing integer := (state->>'direction')::integer;
begin
  if (state->>'instructions')::integer >= (p_board->>'max_instructions')::integer then
    return state || jsonb_build_object('error','Batas instruksi tercapai.');
  end if;
  state := state || jsonb_build_object('instructions',(state->>'instructions')::integer+1);
  if not (state->'executed' @> jsonb_build_array(p_kind)) then
    state := jsonb_set(state,'{executed}',state->'executed'||jsonb_build_array(p_kind));
  end if;
  if p_kind = 'forward' then
    x := x+(array[0,1,0,-1])[facing+1]; y := y+(array[-1,0,1,0])[facing+1];
    point := jsonb_build_object('x',x,'y',y);
    if x<0 or y<0 or x>=(p_board->>'width')::integer or y>=(p_board->>'height')::integer then
      return state || jsonb_build_object('error','Robot menabrak batas papan.','hit_boundary',true);
    elsif p_board->'obstacles' @> jsonb_build_array(point) then
      return state || jsonb_build_object('error','Robot menabrak rintangan.','hit_obstacle',true);
    end if;
    state := state || jsonb_build_object('x',x,'y',y);
    if p_board->'collectibles' @> jsonb_build_array(point)
      and not (state->'collected' @> jsonb_build_array(point)) then
      state := jsonb_set(state,'{collected}',state->'collected'||jsonb_build_array(point));
    end if;
  elsif p_kind = 'left' then state := state || jsonb_build_object('direction',(facing+3)%4);
  elsif p_kind = 'right' then state := state || jsonb_build_object('direction',(facing+1)%4);
  end if;
  return state;
end;
$$;

create or replace function public.arena_program_execute(p_nodes jsonb,p_board jsonb,p_state jsonb)
returns jsonb language plpgsql immutable set search_path = ''
as $$
declare node jsonb; state jsonb := p_state; kind text; iteration integer; condition_value boolean;
begin
  for node in select value from jsonb_array_elements(p_nodes)
  loop
    exit when state->>'error' is not null;
    kind := node->>'type';
    if kind = 'repeat' then
      for iteration in 1..coalesce((node->>'count')::integer,2)
      loop
        if iteration>(p_board->>'max_loop_iterations')::integer then
          state := state||jsonb_build_object('error','Batas pengulangan tercapai.'); exit;
        end if;
        state := public.arena_program_step(kind,p_board,state);
        exit when state->>'error' is not null;
        state := public.arena_program_execute(coalesce(nullif(node->'body','null'::jsonb),'[]'::jsonb),p_board,state);
        exit when state->>'error' is not null;
      end loop;
    elsif kind = 'while' then
      iteration := 0;
      loop
        state := public.arena_program_step(kind,p_board,state);
        exit when state->>'error' is not null;
        condition_value := public.arena_program_condition(coalesce(node->>'condition','path_ahead'),p_board,state);
        exit when not condition_value;
        if iteration >= (p_board->>'max_loop_iterations')::integer then
          state := state||jsonb_build_object('error','Batas pengulangan tercapai.'); exit;
        end if;
        iteration := iteration+1;
        state := public.arena_program_execute(coalesce(nullif(node->'body','null'::jsonb),'[]'::jsonb),p_board,state);
        exit when state->>'error' is not null;
      end loop;
    else
      state := public.arena_program_step(kind,p_board,state);
      exit when state->>'error' is not null;
      if kind in ('if','if_else') then
        condition_value := public.arena_program_condition(coalesce(node->>'condition','path_ahead'),p_board,state);
        if condition_value then
          state := public.arena_program_execute(coalesce(nullif(node->'body','null'::jsonb),'[]'::jsonb),p_board,state);
        elsif kind = 'if_else' then
          state := public.arena_program_execute(coalesce(nullif(node->'else_body','null'::jsonb),'[]'::jsonb),p_board,state);
        end if;
      end if;
    end if;
  end loop;
  return state;
end;
$$;

create or replace function public.arena_run_program(p_board jsonb,p_program jsonb)
returns jsonb language plpgsql immutable set search_path = ''
as $$
declare board jsonb := public.arena_program_defaults(p_board); state jsonb; allowed text[];
  authored integer; correct boolean; start_point jsonb;
begin
  perform public.arena_program_validate_board(board,false);
  if octet_length(p_program::text)>65536 then raise exception 'Program terlalu besar.'; end if;
  select array_agg(value) into allowed from jsonb_array_elements_text(board->'allowed_blocks');
  authored := public.arena_validate_program_nodes(p_program,allowed,(board->>'max_blocks')::integer,(board->>'max_nesting_depth')::integer);
  if authored < 1 then raise exception 'Program harus berisi minimal satu blok.'; end if;
  start_point := jsonb_build_object('x',(board->>'start_x')::integer,'y',(board->>'start_y')::integer);
  state := jsonb_build_object('x',(board->>'start_x')::integer,'y',(board->>'start_y')::integer,
    'direction',(board->>'start_direction')::integer,'instructions',0,'executed','[]'::jsonb,
    'collected',case when board->'collectibles' @> jsonb_build_array(start_point)
      then jsonb_build_array(start_point) else '[]'::jsonb end,
    'hit_boundary',false,'hit_obstacle',false,'error',null);
  state := public.arena_program_execute(p_program,board,state);
  correct := state->>'error' is null and (state->>'x')::integer=(board->>'goal_x')::integer
    and (state->>'y')::integer=(board->>'goal_y')::integer
    and jsonb_array_length(state->'collected')=jsonb_array_length(board->'collectibles')
    and ((state->'executed') @> (board->'required_blocks'));
  if state->>'error' is null and (state->>'x')::integer=(board->>'goal_x')::integer
    and (state->>'y')::integer=(board->>'goal_y')::integer then
    if jsonb_array_length(state->'collected')<jsonb_array_length(board->'collectibles') then
      state := state||jsonb_build_object('error','Masih ada benda yang harus dikumpulkan.');
    elsif not ((state->'executed') @> (board->'required_blocks')) then
      state := state||jsonb_build_object('error','Gunakan blok wajib untuk menyelesaikan misi.');
    end if;
  end if;
  return state||jsonb_build_object('correct',correct,'block_count',authored,
    'instruction_count',(state->>'instructions')::integer,
    'collected_count',jsonb_array_length(state->'collected'));
end;
$$;

create or replace function public.arena_submit_program(p_mission_id uuid,p_program jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare player_id uuid := auth.uid(); mission public.arena_missions%rowtype;
  role_name text; status text; outcome jsonb; first_completion boolean := false;
  awarded integer := 0; best integer; best_instructions integer; total_xp bigint;
begin
  select role,account_status into role_name,status from public.profiles where id=player_id for update;
  if player_id is null or role_name is distinct from 'user' or status is distinct from 'active' then
    raise exception 'Hanya mahasiswa aktif yang dapat mengirim program.' using errcode='42501';
  end if;
  select * into mission from public.arena_missions where id=p_mission_id and is_published for share;
  if not found then raise exception 'Misi tidak tersedia atau belum dipublikasikan.'; end if;
  outcome := public.arena_run_program(public.arena_program_board(mission),p_program);
  if (outcome->>'correct')::boolean then
    insert into public.arena_progress(user_id,mission_id,best_block_count,xp_awarded,solution_program,best_instruction_count)
      values(player_id,mission.id,(outcome->>'block_count')::integer,mission.xp_reward,p_program,(outcome->>'instruction_count')::integer)
      on conflict(user_id,mission_id) do nothing;
    first_completion := found;
    if first_completion then awarded := mission.xp_reward; end if;
    update public.arena_progress set
      best_block_count=least(best_block_count,(outcome->>'block_count')::integer),
      best_instruction_count=case when best_block_count is null
        or (outcome->>'block_count')::integer<best_block_count
        or ((outcome->>'block_count')::integer=best_block_count
          and (best_instruction_count is null or (outcome->>'instruction_count')::integer<best_instruction_count))
        then (outcome->>'instruction_count')::integer else best_instruction_count end,
      solution_program=p_program
      where user_id=player_id and mission_id=mission.id;
    select best_block_count,best_instruction_count into best,best_instructions from public.arena_progress
      where user_id=player_id and mission_id=mission.id;
  end if;
  select coalesce(sum(xp_awarded),0) into total_xp from public.arena_progress where user_id=player_id;
  return outcome||jsonb_build_object('first_completion',first_completion,'xp_awarded',awarded,
    'total_xp',total_xp,'best_block_count',best,'best_instruction_count',best_instructions);
end;
$$;

-- The existing RPC stays compatible, but delegates to the same authoritative
-- interpreter so old clients cannot bypass obstacles, items or required blocks.
create or replace function public.arena_submit_mission(p_mission_id uuid,p_blocks text[])
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare program jsonb; outcome jsonb;
begin
  if p_blocks is null or cardinality(p_blocks) not between 1 and 100
    or array_ndims(p_blocks)<>1 or array_position(p_blocks,null) is not null then
    raise exception 'Program harus berisi 1–100 blok.';
  end if;
  if not (p_blocks <@ array['forward','left','right','hello']::text[]) then
    raise exception 'Program menggunakan blok yang tidak diizinkan.';
  end if;
  select jsonb_agg(jsonb_build_object('type',block) order by position) into program
    from unnest(p_blocks) with ordinality as blocks(block,position);
  outcome := public.arena_submit_program(p_mission_id,program);
  return jsonb_build_object('correct',outcome->'correct','first_completion',outcome->'first_completion',
    'xp_awarded',outcome->'xp_awarded','total_xp',outcome->'total_xp','best_block_count',outcome->'best_block_count');
end;
$$;

-- Pure interpreter helpers are private; clients use only the authorized RPC.
revoke all on function public.arena_program_defaults(jsonb),
  public.arena_program_route_exists(jsonb),
  public.arena_program_validate_board(jsonb,boolean),public.arena_program_board(public.arena_missions),
  public.arena_validate_program_nodes(jsonb,text[],integer,integer,integer),
  public.arena_program_condition(text,jsonb,jsonb),public.arena_program_step(text,jsonb,jsonb),
  public.arena_program_execute(jsonb,jsonb,jsonb),public.arena_run_program(jsonb,jsonb),
  public.arena_submit_program(uuid,jsonb),public.arena_submit_mission(uuid,text[])
  from public,anon,authenticated;
grant execute on function public.arena_submit_program(uuid,jsonb),public.arena_submit_mission(uuid,text[]) to authenticated;

with seeds(id,title,description,order_number,goal_x,goal_y,blocks,reward,config) as (values
  ('a2510000-0000-4000-8000-000000000001','Mulai dari urutan',
    'Pelajari urutan instruksi. Bawa karakter dari kiri bawah ke bendera dengan tiga langkah maju.',
    1,0,1,array['forward','left','right','hello'],30,
    '{"max_blocks":6}'::jsonb),
  ('a2510000-0000-4000-8000-000000000002','Jalur bebas hambatan',
    'Rintangan menutup jalan lurus. Belok dan cari jalur aman menuju bendera.',
    2,2,2,array['forward','left','right','hello'],40,
    '{"max_blocks":12,"obstacles":[{"x":0,"y":3},{"x":1,"y":3},{"x":3,"y":3}]}'::jsonb),
  ('a2510000-0000-4000-8000-000000000003','Kumpulkan tiga kristal',
    'Kumpulkan ketiga kristal dengan melewati petaknya, lalu berhenti di bendera. Kristal terakhir berada di tujuan.',
    3,3,1,array['forward','left','right','hello'],50,
    '{"max_blocks":14,"obstacles":[{"x":1,"y":3},{"x":2,"y":3},{"x":1,"y":2}],"collectibles":[{"x":0,"y":3},{"x":0,"y":1},{"x":3,"y":1}]}'::jsonb),
  ('a2510000-0000-4000-8000-000000000004','Ulangi pola langkah',
    'Amati pola tangga. Gunakan blok Ulangi untuk menempuh jalur dengan maksimal lima blok workspace.',
    4,4,0,array['forward','left','right','repeat'],70,
    '{"max_blocks":5,"required_blocks":["repeat"],"obstacles":[{"x":0,"y":2},{"x":1,"y":1},{"x":2,"y":0},{"x":2,"y":4},{"x":3,"y":3}]}'::jsonb),
  ('a2510000-0000-4000-8000-000000000005','Labirin dengan keputusan',
    'Selama kristal belum habis, periksa jalur depan. Jika terbuka, maju; jika tertutup, belok kanan. Gunakan Selama dan Jika/Jika tidak.',
    5,4,0,array['forward','left','right','if','if_else','while'],100,
    '{"max_blocks":5,"required_blocks":["while","if_else"],"collectibles":[{"x":4,"y":0}],"obstacles":[{"x":1,"y":1},{"x":2,"y":1},{"x":3,"y":1},{"x":4,"y":1},{"x":1,"y":2},{"x":2,"y":2},{"x":3,"y":2},{"x":4,"y":2},{"x":1,"y":3},{"x":2,"y":3},{"x":3,"y":3},{"x":4,"y":3},{"x":1,"y":4},{"x":2,"y":4},{"x":3,"y":4},{"x":4,"y":4}]}'::jsonb)
), level_base as (select coalesce(max(level_number),0) as number from public.arena_missions)
insert into public.arena_missions(id,title,description,level_number,board_size,start_x,start_y,
  start_direction,goal_x,goal_y,allowed_blocks,xp_reward,is_published,programming_config)
select seeds.id::uuid,seeds.title,seeds.description,level_base.number+seeds.order_number,5,0,4,0,
  seeds.goal_x,seeds.goal_y,seeds.blocks,seeds.reward,true,
  jsonb_build_object('schema_version',1,'curriculum_order',seeds.order_number)||seeds.config
  from seeds cross join level_base
  where not exists(select 1 from public.arena_missions existing where existing.id=seeds.id::uuid);

commit;
