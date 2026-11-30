create table if not exists public.course_lessons (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses(id) on delete cascade,
  title text not null,
  description text not null default '',
  content_text text not null default '',
  video_url text,
  resource_url text,
  sort_order integer not null default 0,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists course_lessons_course_order_idx
  on public.course_lessons (course_id, sort_order, created_at);

create table if not exists public.student_lesson_progress (
  user_id uuid not null references public.profiles(id) on delete cascade,
  lesson_id uuid not null references public.course_lessons(id) on delete cascade,
  completed_at timestamptz not null default now(),
  primary key (user_id, lesson_id)
);

create table if not exists public.learning_challenges (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses(id) on delete cascade,
  lesson_id uuid references public.course_lessons(id) on delete set null,
  title text not null,
  description text not null default '',
  available_blocks jsonb not null,
  solution_blocks jsonb not null,
  sort_order integer not null default 0,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint challenge_available_blocks_array
    check (jsonb_typeof(available_blocks) = 'array'),
  constraint challenge_solution_blocks_array
    check (jsonb_typeof(solution_blocks) = 'array')
);

create index if not exists learning_challenges_course_order_idx
  on public.learning_challenges (course_id, sort_order, created_at);

create table if not exists public.student_challenge_attempts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  challenge_id uuid not null references public.learning_challenges(id) on delete cascade,
  submitted_blocks jsonb not null,
  is_correct boolean not null,
  created_at timestamptz not null default now(),
  constraint challenge_attempt_blocks_array
    check (jsonb_typeof(submitted_blocks) = 'array')
);

create index if not exists student_challenge_attempts_user_created_idx
  on public.student_challenge_attempts (user_id, created_at desc);

alter table public.course_enrollments
  add column if not exists completed_lessons integer not null default 0
  check (completed_lessons >= 0);

alter table public.course_lessons enable row level security;
alter table public.student_lesson_progress enable row level security;
alter table public.learning_challenges enable row level security;
alter table public.student_challenge_attempts enable row level security;

create or replace function public.student_is_enrolled_in_course(
  target_course_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.course_enrollments
    where user_id = auth.uid()
      and course_id = target_course_id
  );
$$;

drop policy if exists "Students can view published enrolled lessons"
  on public.course_lessons;
create policy "Students can view published enrolled lessons"
  on public.course_lessons
  for select
  to authenticated
  using (
    is_published
    and public.student_is_enrolled_in_course(course_id)
  );

drop policy if exists "Students can view their lesson progress"
  on public.student_lesson_progress;
create policy "Students can view their lesson progress"
  on public.student_lesson_progress
  for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "Students can view published enrolled challenges"
  on public.learning_challenges;
create policy "Students can view published enrolled challenges"
  on public.learning_challenges
  for select
  to authenticated
  using (
    is_published
    and public.student_is_enrolled_in_course(course_id)
  );

drop policy if exists "Students can view their challenge attempts"
  on public.student_challenge_attempts;
create policy "Students can view their challenge attempts"
  on public.student_challenge_attempts
  for select
  to authenticated
  using (auth.uid() = user_id);

revoke all on function public.student_is_enrolled_in_course(uuid)
  from public, anon;
grant execute on function public.student_is_enrolled_in_course(uuid)
  to authenticated;

grant select on public.course_lessons to authenticated;
grant select on public.student_lesson_progress to authenticated;
grant select on public.learning_challenges to authenticated;
grant select on public.student_challenge_attempts to authenticated;
