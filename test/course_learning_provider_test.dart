import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/courses/data/repositories/course_learning_repository.dart';
import 'package:si_learning/features/courses/domain/models/course_learning_content.dart';
import 'package:si_learning/features/courses/presentation/providers/course_learning_provider.dart';

void main() {
  group('CourseLearningProvider', () {
    test(
      'ignores older course loads that finish after the latest request',
      () async {
        final repository = _PendingCourseLearningRepository();
        final provider = CourseLearningProvider(repository);
        addTearDown(provider.dispose);

        final first = provider.load('course-a');
        final second = provider.load('course-b');
        repository.requests['course-b']!.complete(
          CourseLearningContent.fromMap({
            'course': {'id': 'course-b'},
          }),
        );
        await second;
        repository.requests['course-a']!.complete(
          CourseLearningContent.fromMap({
            'course': {'id': 'course-a'},
          }),
        );
        await first;

        expect(provider.content!.course['id'], 'course-b');
        expect(provider.isLoading, isFalse);
      },
    );
    test('refreshes persisted lesson completion state', () async {
      final provider = CourseLearningProvider(_FakeCourseLearningRepository());
      addTearDown(provider.dispose);

      await provider.load('course-1');
      expect(provider.content!.lessons.single.isCompleted, isFalse);

      final saved = await provider.completeLesson('lesson-1', 'course-1');

      expect(saved, isTrue);
      expect(provider.content!.lessons.single.isCompleted, isTrue);
      expect(provider.errorMessage, isNull);
    });

    test(
      'does not report completion when refreshing saved progress fails',
      () async {
        final provider = CourseLearningProvider(
          _FailingProgressRefreshRepository(),
        );
        addTearDown(provider.dispose);
        await provider.load('course-1');

        final saved = await provider.completeLesson('lesson-1', 'course-1');

        expect(saved, isFalse);
        expect(provider.content!.lessons.single.isCompleted, isFalse);
        expect(provider.errorMessage, 'Progres gagal dimuat ulang.');
        expect(provider.isSaving, isFalse);
      },
    );

    test(
      'requires refreshed completion before reporting a successful save',
      () async {
        final provider = CourseLearningProvider(
          _UnconfirmedCompletionRepository(),
        );
        addTearDown(provider.dispose);
        await provider.load('course-1');

        final saved = await provider.completeLesson('lesson-1', 'course-1');

        expect(saved, isFalse);
        expect(provider.content!.lessons.single.isCompleted, isFalse);
        expect(provider.errorMessage, isNotNull);
        expect(provider.isSaving, isFalse);
      },
    );

    test(
      'exposes server-generated Python only for a correct solution',
      () async {
        final provider = CourseLearningProvider(
          _FakeCourseLearningRepository(),
        );
        addTearDown(provider.dispose);

        final correct = await provider.submitChallenge(
          challengeId: 'challenge-1',
          blocks: ['move_forward', 'say_hello'],
          courseId: 'course-1',
        );

        expect(correct, isTrue);
        expect(provider.generatedPython, 'move_forward()\nprint("Halo!")');
      },
    );

    test(
      'confirms admin mutation while reporting a follow-up refresh failure',
      () async {
        final repository = _FakeCourseLearningRepository()
          ..failAdminContentLoad = true;
        final provider = CourseLearningProvider(repository);
        addTearDown(provider.dispose);

        final saved = await provider.saveLesson(
          courseId: 'course-1',
          title: 'Materi baru',
          description: '',
          contentText: '',
          videoUrl: '',
          resourceUrl: '',
          sortOrder: 1,
        );

        expect(saved, isTrue);
        expect(provider.errorMessage, 'Konten admin gagal dimuat.');
      },
    );

    test(
      'admin write failures retain the error without claiming success',
      () async {
        final repository = _FakeCourseLearningRepository()
          ..failAdminSave = true;
        final provider = CourseLearningProvider(repository);
        addTearDown(provider.dispose);

        final saved = await provider.saveLearningSettings(
          courseId: 'course-1',
          focusDurationMinutes: 25,
        );

        expect(saved, isFalse);
        expect(provider.errorMessage, 'Pengaturan gagal disimpan.');
        expect(provider.focusDurationMinutes, 10);
        expect(provider.isSaving, isFalse);
      },
    );

    test(
      'admin settings refresh from the server after a confirmed save',
      () async {
        final repository = _FakeCourseLearningRepository();
        final provider = CourseLearningProvider(repository);
        addTearDown(provider.dispose);
        await provider.loadAdminContent('course-1');

        final saved = await provider.saveLearningSettings(
          courseId: 'course-1',
          focusDurationMinutes: 25,
        );

        expect(saved, isTrue);
        expect(provider.focusDurationMinutes, 25);
        expect(provider.supportsLearningAuthoring, isTrue);
        expect(provider.errorMessage, isNull);
        expect(repository.adminLoads, ['course-1', 'course-1']);
      },
    );

    test('legacy admin responses do not claim authoring support', () async {
      final repository = _PendingAdminRepository();
      final provider = CourseLearningProvider(repository);
      addTearDown(provider.dispose);
      expect(provider.supportsLearningAuthoring, isFalse);
      final legacy = provider.loadAdminContent('legacy');
      repository.pending['legacy']!.complete({'lessons': [], 'challenges': []});
      await legacy;
      expect(provider.supportsLearningAuthoring, isFalse);
      expect(provider.focusDurationMinutes, 10);

      final current = provider.loadAdminContent('current');
      repository.pending['current']!.complete(_adminData('lesson-1', 10));
      await current;
      expect(provider.supportsLearningAuthoring, isTrue);
    });

    test(
      'admin course switches clear old state and ignore stale load failures',
      () async {
        final repository = _PendingAdminRepository();
        final provider = CourseLearningProvider(repository);
        addTearDown(provider.dispose);
        final first = provider.loadAdminContent('course-a');
        repository.pending['course-a']!.complete(_adminData('lesson-a', 20));
        await first;
        expect(provider.adminLessons.single['id'], 'lesson-a');
        expect(provider.focusDurationMinutes, 20);

        final older = provider.loadAdminContent('course-b');
        expect(provider.adminLessons, isEmpty);
        expect(provider.focusDurationMinutes, 10);
        final latest = provider.loadAdminContent('course-c');
        repository.pending['course-c']!.complete(_adminData('lesson-c', 35));
        await latest;
        repository.pending['course-b']!.completeError(
          Exception('Permintaan lama.'),
        );
        await older;

        expect(provider.adminLessons.single['id'], 'lesson-c');
        expect(provider.focusDurationMinutes, 35);
        expect(provider.errorMessage, isNull);
        expect(provider.isLoading, isFalse);
      },
    );

    test(
      'a save finishing after a course switch does not reload the old course',
      () async {
        final repository = _PendingAdminSaveRepository();
        final provider = CourseLearningProvider(repository);
        addTearDown(provider.dispose);
        await provider.loadAdminContent('course-a');
        final saved = provider.saveLearningSettings(
          courseId: 'course-a',
          focusDurationMinutes: 35,
        );
        await provider.loadAdminContent('course-b');
        repository.pendingSave.complete();

        expect(await saved, isTrue);
        expect(repository.adminLoads, ['course-a', 'course-b']);
        expect(provider.focusDurationMinutes, 10);
        expect(provider.isSaving, isFalse);
      },
    );

    test('pending admin requests remain silent after disposal', () async {
      final repository = _PendingAdminRepository();
      final provider = CourseLearningProvider(repository);
      var notifications = 0;
      provider.addListener(() => notifications++);
      final pending = provider.loadAdminContent('course-a');
      provider.dispose();
      final beforeCompletion = notifications;
      repository.pending['course-a']!.complete(_adminData('lesson-a', 20));
      await pending;

      expect(notifications, beforeCompletion);
      expect(provider.adminLessons, isEmpty);
    });
  });
}

class _PendingCourseLearningRepository extends _FakeCourseLearningRepository {
  final requests = <String, Completer<CourseLearningContent>>{};

  @override
  Future<CourseLearningContent> loadStudentCourse(String courseId) {
    final request = Completer<CourseLearningContent>();
    requests[courseId] = request;
    return request.future;
  }
}

class _FailingProgressRefreshRepository extends _FakeCourseLearningRepository {
  bool saved = false;

  @override
  Future<Map<String, dynamic>> completeLesson(String lessonId) async {
    saved = true;
    return {'completed_lessons': 1, 'progress_percent': 100};
  }

  @override
  Future<CourseLearningContent> loadStudentCourse(String courseId) {
    if (saved) throw Exception('Progres gagal dimuat ulang.');
    return super.loadStudentCourse(courseId);
  }
}

class _UnconfirmedCompletionRepository extends _FakeCourseLearningRepository {
  @override
  Future<Map<String, dynamic>> completeLesson(String lessonId) async => {
    'completed_lessons': 1,
    'progress_percent': 100,
  };
}

class _FakeCourseLearningRepository implements CourseLearningRepository {
  bool _lessonCompleted = false;
  bool failAdminContentLoad = false;
  bool failAdminSave = false;
  int adminFocusDuration = 10;
  final adminLoads = <String>[];

  @override
  Future<CourseLearningContent> loadStudentCourse(String courseId) async =>
      CourseLearningContent.fromMap({
        'course': {'id': courseId, 'title': 'Dasar Pemrograman'},
        'lessons': [
          {
            'id': 'lesson-1',
            'title': 'Perintah pertama',
            'description': 'Belajar menyusun perintah.',
            'content_text': 'Mulai dari perintah sederhana.',
            'sort_order': 1,
          },
        ],
        'challenges': [],
        'completed_lessons': _lessonCompleted
            ? [
                {'lesson_id': 'lesson-1'},
              ]
            : [],
        'challenge_attempts': [],
      });

  @override
  Future<Map<String, dynamic>> completeLesson(String lessonId) async {
    _lessonCompleted = true;
    return {'completed_lessons': 1, 'progress_percent': 100};
  }

  @override
  Future<Map<String, dynamic>> submitChallenge({
    required String challengeId,
    required List<String> blocks,
  }) async => {
    'is_correct': blocks.join(',') == 'move_forward,say_hello',
    'python_code': blocks.join(',') == 'move_forward,say_hello'
        ? 'move_forward()\nprint("Halo!")'
        : null,
  };

  @override
  Future<Map<String, dynamic>> loadAdminContent(String courseId) async {
    adminLoads.add(courseId);
    if (failAdminContentLoad) throw Exception('Konten admin gagal dimuat.');
    return {
      'lessons': [],
      'challenges': [],
      'settings': {'focus_duration_minutes': adminFocusDuration},
    };
  }

  @override
  Future<void> saveLesson({
    String? id,
    required String courseId,
    required String title,
    required String description,
    required String contentText,
    required String videoUrl,
    required String resourceUrl,
    required int sortOrder,
    bool isPublished = true,
    List<LessonReflection> reflectionPrompts = const [],
  }) async {}

  @override
  Future<void> deleteLesson(String id) async {}

  @override
  Future<void> saveChallenge({
    String? id,
    required String courseId,
    required String lessonId,
    required String title,
    required String description,
    required List<String> availableBlocks,
    required List<String> solutionBlocks,
    required int sortOrder,
    bool isPublished = true,
  }) async {}

  @override
  Future<void> deleteChallenge(String id) async {}

  @override
  Future<void> saveLearningSettings({
    required String courseId,
    required int focusDurationMinutes,
  }) async {
    if (failAdminSave) throw Exception('Pengaturan gagal disimpan.');
    adminFocusDuration = focusDurationMinutes;
  }
}

Map<String, dynamic> _adminData(String lessonId, int duration) => {
  'lessons': [
    {'id': lessonId},
  ],
  'challenges': [],
  'settings': {'focus_duration_minutes': duration},
};

class _PendingAdminRepository extends _FakeCourseLearningRepository {
  final pending = <String, Completer<Map<String, dynamic>>>{};

  @override
  Future<Map<String, dynamic>> loadAdminContent(String courseId) {
    final completer = Completer<Map<String, dynamic>>();
    pending[courseId] = completer;
    return completer.future;
  }
}

class _PendingAdminSaveRepository extends _FakeCourseLearningRepository {
  final pendingSave = Completer<void>();

  @override
  Future<void> saveLearningSettings({
    required String courseId,
    required int focusDurationMinutes,
  }) => pendingSave.future;
}
