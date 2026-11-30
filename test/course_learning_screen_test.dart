import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:si_learning/features/courses/data/repositories/course_learning_repository.dart';
import 'package:si_learning/features/courses/domain/models/course.dart';
import 'package:si_learning/features/courses/domain/models/course_learning_content.dart';
import 'package:si_learning/features/courses/presentation/providers/course_learning_provider.dart';
import 'package:si_learning/features/courses/presentation/screens/block_challenge_screen.dart';
import 'package:si_learning/features/courses/presentation/screens/course_learning_screen.dart';
import 'package:si_learning/features/dashboard/data/repositories/student_learning_repository.dart';
import 'package:si_learning/features/dashboard/domain/models/student_learning_data.dart';
import 'package:si_learning/features/dashboard/presentation/providers/student_learning_provider.dart';

void main() {
  group('CourseLearningScreen', () {
    testWidgets(
      'student companion uses saved course duration and lesson reflections',
      (tester) async {
        await _mount(
          tester,
          repository: _FakeCourseLearningRepository()
            ..focusDurationMinutes = 25
            ..firstLessonReflections = [
              {
                'role': 'Analis layanan',
                'prompt': 'Petakan layanan peminjaman buku.',
                'inspiration': 'Mulai dari kebutuhan anggota perpustakaan.',
              },
            ],
        );

        expect(find.text('25:00'), findsOneWidget);
        expect(
          find.widgetWithText(ChoiceChip, 'Analis layanan'),
          findsOneWidget,
        );
        expect(find.text('Petakan layanan peminjaman buku.'), findsOneWidget);
        final inspiration = find.text('Lihat inspirasi');
        await tester.ensureVisible(inspiration);
        await tester.pumpAndSettle();
        await tester.tap(inspiration);
        await tester.pumpAndSettle();
        expect(
          find.text('Mulai dari kebutuhan anggota perpustakaan.'),
          findsOneWidget,
        );

        await _tap(tester, 'lesson-step-lesson-2');

        expect(find.widgetWithText(ChoiceChip, 'Analis layanan'), findsNothing);
        expect(find.byType(ChoiceChip), findsNWidgets(3));
        expect(
          find.text('Mulai dari kebutuhan anggota perpustakaan.'),
          findsNothing,
        );
        expect(find.text('25:00'), findsOneWidget);
      },
    );
    testWidgets('lesson path selects the matching reader without saving', (
      tester,
    ) async {
      final harness = await _mount(tester);

      _expectReader(_firstBody);
      await _tap(tester, 'lesson-step-lesson-3');

      _expectReader(_thirdBody);
      expect(_readerText(_firstBody), findsNothing);
      expect(harness.repository.saveCalls, isEmpty);
      expect(find.byType(BlockChallengeScreen), findsNothing);
      expect(find.text('Misi di halaman game'), findsNothing);
      expect(harness.parentLearning.content, isNull);
      expect(_scopedLearning(tester), isNot(same(harness.parentLearning)));
    });

    testWidgets('resumes from the first incomplete persisted lesson', (
      tester,
    ) async {
      await _mount(
        tester,
        repository: _FakeCourseLearningRepository()
          ..completedLessonIds.add('lesson-1'),
      );

      _expectReader(_secondBody);
      expect(
        _scopedLearning(tester).content!.lessons.first.isCompleted,
        isTrue,
      );

      await _tap(tester, 'lesson-step-lesson-3');
      _expectReader(_thirdBody);
      await _tap(tester, 'continue-learning');
      _expectReader(_secondBody);
    });

    testWidgets(
      'reader text controls change font size without changing lessons',
      (tester) async {
        final harness = await _mount(tester);
        await _tap(tester, 'lesson-step-lesson-2');
        final originalSize = _readingText(tester).style!.fontSize!;

        await _tap(tester, 'reader-font-increase');

        expect(_readingText(tester).style!.fontSize, originalSize + 1);
        _expectReader(_secondBody);

        await _tap(tester, 'reader-font-decrease');

        expect(_readingText(tester).style!.fontSize, originalSize);
        _expectReader(_secondBody);
        expect(harness.repository.saveCalls, isEmpty);
      },
    );

    testWidgets('focus mode preserves the selected lesson and active timer', (
      tester,
    ) async {
      final harness = await _mount(tester);
      await _tap(tester, 'lesson-step-lesson-2');
      final startTimer = find.widgetWithText(FilledButton, 'Mulai fokus');
      await tester.ensureVisible(startTimer);
      await tester.pumpAndSettle();
      await tester.tap(startTimer);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Jeda'), findsOneWidget);

      await _tap(tester, 'focus-mode');

      _expectReader(_secondBody);
      expect(find.byKey(const ValueKey('continue-learning')), findsNothing);
      expect(find.byKey(const ValueKey('lesson-step-lesson-2')), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Jeda'), findsOneWidget);

      await _tap(tester, 'focus-mode');

      _expectReader(_secondBody);
      expect(find.byKey(const ValueKey('continue-learning')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('lesson-step-lesson-2')),
        findsOneWidget,
      );
      expect(find.widgetWithText(FilledButton, 'Jeda'), findsOneWidget);
      expect(harness.repository.saveCalls, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('refresh keeps selection by ID as other lessons change', (
      tester,
    ) async {
      final harness = await _mount(tester);
      await _tap(tester, 'lesson-step-lesson-2');
      final originalLessons = harness.repository.content.lessons;
      harness.repository.lessonOverride = [
        _lessonRow(originalLessons[2]),
        _lessonRow(originalLessons[1]),
        _lessonRow(originalLessons[0]),
      ];

      await _refresh(tester);

      _expectReader(_secondBody);
      expect(
        _scopedLearning(tester).content!.lessons.map((lesson) => lesson.id),
        ['lesson-3', 'lesson-2', 'lesson-1'],
      );

      harness.repository.lessonOverride!.removeAt(0);
      await _refresh(tester);
      _expectReader(_secondBody);

      harness.repository.lessonOverride!.removeAt(0);
      await _refresh(tester);
      _expectReader(_firstBody);
      expect(harness.repository.saveCalls, isEmpty);
    });

    testWidgets('saves persisted progress and waits for explicit next', (
      tester,
    ) async {
      final harness = await _mount(tester);

      await _tap(tester, 'complete-lesson');

      expect(harness.repository.saveCalls, ['lesson-1']);
      expect(harness.repository.completedLessonIds, {'lesson-1'});
      expect(
        _scopedLearning(tester).content!.lessons.first.isCompleted,
        isTrue,
      );
      expect(harness.dashboard.averageProgressPercent, 33);
      expect(harness.dashboardRepository.loadCalls, 1);
      expect(find.text('Progres tersimpan'), findsWidgets);
      _expectReader(_firstBody);

      await _tap(tester, 'next-lesson');
      _expectReader(_secondBody);
      await _tap(tester, 'previous-lesson');
      _expectReader(_firstBody);
      expect(harness.repository.saveCalls, hasLength(1));
    });

    testWidgets(
      'a failed save keeps the current lesson and reports the error',
      (tester) async {
        final repository = _FakeCourseLearningRepository()..failSave = true;
        final harness = await _mount(tester, repository: repository);

        await _tap(tester, 'lesson-step-lesson-2');
        await _tap(tester, 'complete-lesson');

        _expectReader(_secondBody);
        expect(find.text('Progres belum dapat disimpan.'), findsWidgets);
        expect(find.text('Progres tersimpan'), findsNothing);
        expect(repository.completedLessonIds, isEmpty);
        expect(_scopedLearning(tester).content!.completedLessonIds, isEmpty);
        expect(harness.dashboardRepository.loadCalls, 0);
      },
    );

    testWidgets('a failed progress refresh reports the error and can retry', (
      tester,
    ) async {
      final repository = _FakeCourseLearningRepository()
        ..failReloadAfterSave = true;
      await _mount(tester, repository: repository);

      await _tap(tester, 'complete-lesson');

      _expectReader(_firstBody);
      expect(repository.completedLessonIds, {'lesson-1'});
      expect(_scopedLearning(tester).content!.completedLessonIds, isEmpty);
      expect(
        find.text('Materi gagal dimuat ulang setelah penyimpanan.'),
        findsWidgets,
      );
      expect(find.text('Progres tersimpan'), findsNothing);

      repository.failReloadAfterSave = false;
      await _tap(tester, 'retry-learning');

      expect(_scopedLearning(tester).content!.completedLessonIds, {'lesson-1'});
      expect(
        find.text('Materi gagal dimuat ulang setelah penyimpanan.'),
        findsNothing,
      );
      expect(repository.saveCalls, ['lesson-1']);
    });

    testWidgets('shows completion only for fully persisted lesson progress', (
      tester,
    ) async {
      await _mount(
        tester,
        repository: _FakeCourseLearningRepository()
          ..completedLessonIds.addAll(['lesson-1', 'lesson-2', 'lesson-3']),
      );

      expect(find.text('Semua materi selesai'), findsWidgets);
      expect(
        _scopedLearning(
          tester,
        ).content!.lessons.every((lesson) => lesson.isCompleted),
        isTrue,
      );
    });

    testWidgets('handles a course with no published lessons', (tester) async {
      await _mount(
        tester,
        repository: _FakeCourseLearningRepository()..hasLessons = false,
      );

      expect(find.byKey(const ValueKey('learning-empty')), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-reader')), findsNothing);
      expect(find.byKey(const ValueKey('complete-lesson')), findsNothing);
      expect(find.text('Semua materi selesai'), findsNothing);
      expect(find.byType(BlockChallengeScreen), findsNothing);
    });

    testWidgets('reports an initial load failure and retries real content', (
      tester,
    ) async {
      final repository = _FakeCourseLearningRepository()..failLoad = true;
      await _mount(tester, repository: repository);

      expect(find.byKey(const ValueKey('learning-error')), findsOneWidget);
      expect(find.text('Materi gagal dimuat.'), findsWidgets);
      expect(find.byKey(const ValueKey('lesson-reader')), findsNothing);

      repository.failLoad = false;
      await _tap(tester, 'retry-learning');

      _expectReader(_firstBody);
      expect(repository.loadCalls, 2);
      expect(find.byKey(const ValueKey('learning-error')), findsNothing);
    });

    testWidgets('closing during loading safely disposes the scoped provider', (
      tester,
    ) async {
      final pending = Completer<CourseLearningContent>();
      final repository = _FakeCourseLearningRepository()..pendingLoad = pending;
      await _mount(tester, repository: repository, settle: false);

      expect(find.byType(CircularProgressIndicator), findsWidgets);
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      pending.complete(repository.content);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    for (final size in [const Size(320, 720), const Size(1024, 600)]) {
      testWidgets('fits $size with larger text while navigating lessons', (
        tester,
      ) async {
        await _mount(tester, size: size, textScale: 1.3);
        expect(tester.takeException(), isNull);

        await _tap(tester, 'lesson-step-lesson-2');
        _expectReader(_secondBody);
        expect(tester.takeException(), isNull);

        await _tap(tester, 'next-lesson');
        _expectReader(_thirdBody);
        expect(tester.takeException(), isNull);

        await _tap(tester, 'previous-lesson');
        _expectReader(_secondBody);
        expect(tester.takeException(), isNull);
      });
    }
  });
}

const _course = Course(
  id: 'course-1',
  title: 'Analisis dan Perancangan Sistem',
  slug: 'analisis-perancangan-sistem',
  status: 'published',
  categoryName: 'Sistem Informasi',
  description:
      'Pelajari cara menerjemahkan proses organisasi menjadi rancangan '
      'sistem informasi yang bermanfaat.',
);

const _firstBody =
    'Petakan proses bisnis sebelum memilih solusi teknologi. '
    'Identifikasi aktor, aktivitas, masukan, dan keluaran organisasi.';
const _secondBody =
    'Kebutuhan fungsional menjelaskan layanan yang harus disediakan sistem. '
    'Validasikan kebutuhan bersama pengguna dan pemangku kepentingan.';
const _thirdBody =
    'Model data menghubungkan entitas, atribut, dan relasi. '
    'Gunakan kebutuhan bisnis sebagai dasar rancangan basis data.';

Finder _readerText(String body) => find.descendant(
  of: find.byKey(const ValueKey('lesson-reader')),
  matching: find.text(body),
);

void _expectReader(String body) {
  expect(find.byKey(const ValueKey('lesson-reader')), findsOneWidget);
  expect(_readerText(body), findsOneWidget);
}

SelectableText _readingText(WidgetTester tester) =>
    tester.widget<SelectableText>(
      find.descendant(
        of: find.byKey(const ValueKey('lesson-reader')),
        matching: find.byType(SelectableText),
      ),
    );

Map<String, dynamic> _lessonRow(CourseLesson lesson) => {
  'id': lesson.id,
  'title': lesson.title,
  'description': lesson.description,
  'content_text': lesson.contentText,
  'sort_order': lesson.sortOrder,
};

Future<void> _refresh(WidgetTester tester) async {
  await tester
      .widget<RefreshIndicator>(find.byType(RefreshIndicator))
      .onRefresh();
  await tester.pumpAndSettle();
}

CourseLearningProvider _scopedLearning(WidgetTester tester) => tester
    .element(find.byKey(const ValueKey('lesson-reader')))
    .read<CourseLearningProvider>();

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<_Harness> _mount(
  WidgetTester tester, {
  _FakeCourseLearningRepository? repository,
  Size size = const Size(1200, 1000),
  double textScale = 1,
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final learningRepository = repository ?? _FakeCourseLearningRepository();
  final parentLearning = CourseLearningProvider(learningRepository);
  final dashboardRepository = _FakeStudentLearningRepository(
    learningRepository,
  );
  final dashboard = StudentLearningProvider(dashboardRepository);
  addTearDown(parentLearning.dispose);
  addTearDown(dashboard.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: parentLearning),
        ChangeNotifierProvider.value(value: dashboard),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const CourseLearningScreen(course: _course),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return _Harness(
    repository: learningRepository,
    parentLearning: parentLearning,
    dashboardRepository: dashboardRepository,
    dashboard: dashboard,
  );
}

class _Harness {
  const _Harness({
    required this.repository,
    required this.parentLearning,
    required this.dashboardRepository,
    required this.dashboard,
  });

  final _FakeCourseLearningRepository repository;
  final CourseLearningProvider parentLearning;
  final _FakeStudentLearningRepository dashboardRepository;
  final StudentLearningProvider dashboard;
}

class _FakeCourseLearningRepository implements CourseLearningRepository {
  final completedLessonIds = <String>{};
  final saveCalls = <String>[];
  bool hasLessons = true;
  bool failLoad = false;
  bool failSave = false;
  bool failReloadAfterSave = false;
  int loadCalls = 0;
  Completer<CourseLearningContent>? pendingLoad;
  List<Map<String, dynamic>>? lessonOverride;
  int focusDurationMinutes = 10;
  List<Map<String, dynamic>> firstLessonReflections = [];

  CourseLearningContent get content => CourseLearningContent.fromMap({
    'course': {
      'id': _course.id,
      'title': _course.title,
      'focus_duration_minutes': focusDurationMinutes,
    },
    'lessons': hasLessons
        ? lessonOverride ??
              [
                {
                  'id': 'lesson-1',
                  'reflection_prompts': firstLessonReflections,
                  'title': 'Memetakan proses bisnis',
                  'description': 'Kenali alur kerja organisasi.',
                  'content_text': _firstBody,
                  'sort_order': 1,
                },
                {
                  'id': 'lesson-2',
                  'title': 'Menyusun kebutuhan sistem',
                  'description': 'Ubah masalah menjadi kebutuhan terukur.',
                  'content_text': _secondBody,
                  'sort_order': 2,
                },
                {
                  'id': 'lesson-3',
                  'title': 'Merancang model data',
                  'description': 'Hubungkan data dengan kebutuhan bisnis.',
                  'content_text': _thirdBody,
                  'sort_order': 3,
                },
              ]
        : [],
    'challenges': [
      {
        'id': 'challenge-1',
        'title': 'Misi di halaman game',
        'available_blocks': ['move_forward'],
      },
    ],
    'completed_lessons': [
      for (final id in completedLessonIds) {'lesson_id': id},
    ],
    'challenge_attempts': [],
  });

  @override
  Future<CourseLearningContent> loadStudentCourse(String courseId) async {
    loadCalls++;
    if (pendingLoad != null) return pendingLoad!.future;
    if (failLoad) throw Exception('Materi gagal dimuat.');
    if (failReloadAfterSave && saveCalls.isNotEmpty) {
      throw Exception('Materi gagal dimuat ulang setelah penyimpanan.');
    }
    return content;
  }

  @override
  Future<Map<String, dynamic>> completeLesson(String lessonId) async {
    saveCalls.add(lessonId);
    if (failSave) throw Exception('Progres belum dapat disimpan.');
    completedLessonIds.add(lessonId);
    return {
      'completed_lessons': completedLessonIds.length,
      'progress_percent': (completedLessonIds.length / 3 * 100).round(),
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeStudentLearningRepository implements StudentLearningRepository {
  _FakeStudentLearningRepository(this.learningRepository);

  final _FakeCourseLearningRepository learningRepository;
  int loadCalls = 0;

  @override
  Future<StudentLearningDashboardData> getDashboard() async {
    loadCalls++;
    return (
      enrollments: [
        {
          'course_id': _course.id,
          'progress_percent':
              (learningRepository.completedLessonIds.length / 3 * 100).round(),
          'courses': {'title': _course.title},
        },
      ],
      activities: <Map<String, dynamic>>[],
    );
  }

  @override
  Future<void> enroll(String courseId) async {}
}
