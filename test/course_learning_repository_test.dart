import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/courses/data/repositories/course_learning_repository.dart';
import 'package:si_learning/features/courses/domain/models/course_learning_content.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'lesson updates send explicit draft state and authored reflections',
    () async {
      final client = _FakeSupabaseClient();
      final repository = CourseLearningRepository(client);

      await repository.saveLesson(
        id: 'lesson-1',
        courseId: 'course-1',
        title: 'Kebutuhan sistem',
        description: 'Baca kebutuhan bisnis.',
        contentText: 'Isi materi',
        videoUrl: '',
        resourceUrl: 'https://example.com/modul.pdf',
        sortOrder: 3,
        isPublished: false,
        reflectionPrompts: const [
          LessonReflection(
            role: 'Analis',
            prompt: 'Siapa pengguna?',
            inspiration: 'Petakan aktor.',
          ),
        ],
      );

      expect(client.functions.lastPayload, {
        'action': 'update_lesson',
        'id': 'lesson-1',
        'course_id': 'course-1',
        'title': 'Kebutuhan sistem',
        'description': 'Baca kebutuhan bisnis.',
        'content_text': 'Isi materi',
        'video_url': '',
        'resource_url': 'https://example.com/modul.pdf',
        'sort_order': 3,
        'is_published': false,
        'reflection_prompts': [
          {
            'role': 'Analis',
            'prompt': 'Siapa pengguna?',
            'inspiration': 'Petakan aktor.',
          },
        ],
      });
    },
  );

  test(
    'legacy lesson callers keep published and default-reflection behavior',
    () async {
      final client = _FakeSupabaseClient();
      final repository = CourseLearningRepository(client);
      await repository.saveLesson(
        courseId: 'course-1',
        title: 'Materi',
        description: '',
        contentText: 'Isi',
        videoUrl: '',
        resourceUrl: '',
        sortOrder: 0,
      );

      expect(client.functions.lastPayload['action'], 'create_lesson');
      expect(client.functions.lastPayload['is_published'], isTrue);
      expect(client.functions.lastPayload['reflection_prompts'], isEmpty);
    },
  );

  test(
    'game publication is explicit and settings update only learning fields',
    () async {
      final client = _FakeSupabaseClient();
      final repository = CourseLearningRepository(client);
      await repository.saveChallenge(
        courseId: 'course-1',
        lessonId: '',
        title: 'Misi',
        description: '',
        availableBlocks: ['move_forward'],
        solutionBlocks: ['move_forward'],
        sortOrder: 0,
        isPublished: false,
      );
      expect(client.functions.lastPayload['action'], 'create_challenge');
      expect(client.functions.lastPayload['is_published'], isFalse);

      await repository.saveLearningSettings(
        courseId: 'course-1',
        focusDurationMinutes: 25,
      );

      expect(client.functions.lastPayload, {
        'action': 'update_learning_settings',
        'course_id': 'course-1',
        'focus_duration_minutes': 25,
      });
    },
  );
}

class _FakeSupabaseClient implements SupabaseClient {
  @override
  final _FakeFunctionsClient functions = _FakeFunctionsClient();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFunctionsClient implements FunctionsClient {
  Map<String, dynamic> lastPayload = {};

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #invoke) {
      expect(invocation.positionalArguments.single, 'manage-courses');
      lastPayload = Map<String, dynamic>.from(
        invocation.namedArguments[#body] as Map,
      );
      return Future<FunctionResponse>.value(
        const FunctionResponse(status: 200, data: {'data': {}}),
      );
    }
    return super.noSuchMethod(invocation);
  }
}
