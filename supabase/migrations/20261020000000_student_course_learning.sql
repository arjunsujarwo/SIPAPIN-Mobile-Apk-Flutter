create table if not exists public.course_enrollments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  course_id uuid not null references public.courses(id) on delete cascade,
  progress_percent smallint not null default 0
    check (progress_percent between 0 and 100),
  enrolled_at timestamptz not null default now(),
  unique (user_id, course_id)
);

create index if not exists course_enrollments_user_enrolled_idx
  on public.course_enrollments (user_id, enrolled_at desc);

create table if not exists public.student_activities (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  course_id uuid references public.courses(id) on delete set null,
  activity_type text not null
    check (activity_type in ('course_enrolled', 'course_progress')),
  title text not null,
  created_at timestamptz not null default now()
);

create index if not exists student_activities_user_created_idx
  on public.student_activities (user_id, created_at desc);

alter table public.course_enrollments enable row level security;
alter table public.student_activities enable row level security;

drop policy if exists "Students can view their own enrollments"
  on public.course_enrollments;
create policy "Students can view their own enrollments"
  on public.course_enrollments
  for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "Students can enroll themselves"
  on public.course_enrollments;
create policy "Students can enroll themselves"
  on public.course_enrollments
  for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "Students can view their own activities"
  on public.student_activities;
create policy "Students can view their own activities"
  on public.student_activities
  for select
  to authenticated
  using (auth.uid() = user_id);

create or replace function public.validate_student_course_enrollment()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (
    select 1
    from public.profiles
    where id = new.user_id
      and account_status = 'active'
      and role = 'user'
  ) then
    raise exception 'Hanya mahasiswa aktif yang dapat mengikuti kursus.';
  end if;

  if not exists (
    select 1
    from public.courses
    where id = new.course_id
      and status = 'published'
  ) then
    raise exception 'Kursus tidak tersedia untuk diikuti.';
  end if;

  return new;
end;
$$;

create or replace function public.record_student_course_enrollment()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  enrolled_course_title text;
begin
  select title
  into enrolled_course_title
  from public.courses
  where id = new.course_id;

  insert into public.student_activities (
    user_id,
    course_id,
    activity_type,
    title
  )
  values (
    new.user_id,
    new.course_id,
    'course_enrolled',
    'Mulai mengikuti kursus ' || enrolled_course_title
  );

  return new;
end;
$$;

drop trigger if exists validate_student_course_enrollment
  on public.course_enrollments;
create trigger validate_student_course_enrollment
  before insert on public.course_enrollments
  for each row
  execute function public.validate_student_course_enrollment();

drop trigger if exists record_student_course_enrollment
  on public.course_enrollments;
create trigger record_student_course_enrollment
  after insert on public.course_enrollments
  for each row
  execute function public.record_student_course_enrollment();

revoke all on function public.validate_student_course_enrollment()
  from public, anon, authenticated;
revoke all on function public.record_student_course_enrollment()
  from public, anon, authenticated;

grant select, insert on public.course_enrollments to authenticated;
grant select on public.student_activities to authenticated;
