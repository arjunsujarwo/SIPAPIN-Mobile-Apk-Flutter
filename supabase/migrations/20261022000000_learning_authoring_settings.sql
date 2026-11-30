begin;

alter table public.course_lessons
  add column if not exists reflection_prompts jsonb not null default '[]'::jsonb;

alter table public.course_lessons
  drop constraint if exists course_lessons_reflection_prompts_array;
alter table public.course_lessons
  add constraint course_lessons_reflection_prompts_array
  check (jsonb_typeof(reflection_prompts) = 'array');

alter table public.courses
  add column if not exists focus_duration_minutes integer not null default 10;

alter table public.courses
  drop constraint if exists courses_focus_duration_minutes_range;
alter table public.courses
  add constraint courses_focus_duration_minutes_range
  check (focus_duration_minutes between 5 and 60);

-- Reuse one calculation for lesson authoring and student completions.
-- Lock the course so simultaneous publication/completion changes serialize.
create or replace function public.refresh_course_learning_progress(
  target_course_id uuid,
  target_user_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform 1 from public.courses
  where id = target_course_id
  for update;

  with published_total as (
    select count(*)::integer as total
    from public.course_lessons
    where course_id = target_course_id and is_published
  ), enrollment_progress as (
    select enrollment.id, count(progress.lesson_id)::integer as completed
    from public.course_enrollments as enrollment
    left join public.course_lessons as lesson
      on lesson.course_id = enrollment.course_id and lesson.is_published
    left join public.student_lesson_progress as progress
      on progress.lesson_id = lesson.id and progress.user_id = enrollment.user_id
    where enrollment.course_id = target_course_id
      and (target_user_id is null or enrollment.user_id = target_user_id)
    group by enrollment.id
  )
  update public.course_enrollments as enrollment
  set completed_lessons = enrollment_progress.completed,
      progress_percent = case
        when published_total.total = 0 then 0
        else least(100, greatest(0, round(
          enrollment_progress.completed::numeric * 100 / published_total.total
        )))::smallint
      end
  from enrollment_progress cross join published_total
  where enrollment.id = enrollment_progress.id;
end;
$$;

create or replace function public.refresh_progress_after_lesson_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    perform public.refresh_course_learning_progress(old.course_id);
    return old;
  end if;

  if tg_op = 'UPDATE' and old.course_id is distinct from new.course_id then
    -- A direct database move must refresh both courses in a stable lock order.
    perform 1 from public.courses
    where id in (old.course_id, new.course_id)
    order by id for update;
    perform public.refresh_course_learning_progress(old.course_id);
  end if;
  perform public.refresh_course_learning_progress(new.course_id);
  return new;
end;
$$;

drop trigger if exists refresh_progress_after_lesson_change on public.course_lessons;
create trigger refresh_progress_after_lesson_change
  after insert or delete or update of is_published, course_id
  on public.course_lessons
  for each row execute function public.refresh_progress_after_lesson_change();

revoke all on function public.refresh_course_learning_progress(uuid, uuid)
  from public, anon, authenticated;
revoke all on function public.refresh_progress_after_lesson_change()
  from public, anon, authenticated;
grant execute on function public.refresh_course_learning_progress(uuid, uuid)
  to service_role;

-- Repair cached counts for existing enrollments, excluding hidden drafts.
do $$
declare
  enrolled_course record;
begin
  for enrolled_course in
    select distinct course_id from public.course_enrollments order by course_id
  loop
    perform public.refresh_course_learning_progress(enrolled_course.course_id);
  end loop;
end;
$$;

commit;
