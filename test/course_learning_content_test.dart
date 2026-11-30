import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/courses/domain/models/course_learning_content.dart';

void main() {
  test('lesson reflections round trip through canonical role JSON', () {
    final reflection = LessonReflection.fromMap({
      'role': ' Analis bisnis ',
      'prompt': ' Apa kebutuhan pengguna? ',
      'inspiration': ' Mulai dengan wawancara pengguna. ',
    });

    expect(reflection.toJson(), {
      'role': 'Analis bisnis',
      'prompt': 'Apa kebutuhan pengguna?',
      'inspiration': 'Mulai dengan wawancara pengguna.',
    });
    expect(LessonReflection.defaults.map((item) => item.role), [
      'Analis sistem',
      'Perancang data',
      'Pengembang',
    ]);
  });

  test(
    'lesson parsing preserves draft status and ignores malformed reflections',
    () {
      final lesson = CourseLesson.fromMap({
        'id': 'lesson-1',
        'is_published': false,
        'reflection_prompts': [
          {
            'role': 'Analis',
            'prompt': 'Mengapa?',
            'inspiration': 'Telusuri proses.',
          },
          {'role': '', 'prompt': 'Pertanyaan', 'inspiration': 'Contoh'},
          'invalid',
          {'role': 25},
        ],
      });

      expect(lesson.isPublished, isFalse);
      expect(lesson.reflectionPrompts.single.role, 'Analis');
      final legacy = CourseLesson.fromMap({'id': 'legacy'});
      expect(legacy.isPublished, isTrue);
      expect(legacy.reflectionPrompts, isEmpty);
    },
  );

  test(
    'focus duration accepts integer bounds and defaults safely for old data',
    () {
      for (final duration in [5, 25, 60]) {
        final content = CourseLearningContent.fromMap({
          'course': {'focus_duration_minutes': duration},
        });
        expect(content.focusDurationMinutes, duration);
      }
      for (final duration in [null, '25', 4, 61, 5.5, true]) {
        final content = CourseLearningContent.fromMap({
          'course': {'focus_duration_minutes': duration},
        });
        expect(content.focusDurationMinutes, 10);
      }
    },
  );
}
