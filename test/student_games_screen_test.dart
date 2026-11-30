import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:si_learning/features/courses/data/repositories/course_learning_repository.dart';
import 'package:si_learning/features/courses/domain/models/course.dart';
import 'package:si_learning/features/courses/domain/models/course_learning_content.dart';
import 'package:si_learning/features/courses/presentation/providers/course_learning_provider.dart';
import 'package:si_learning/features/courses/presentation/screens/block_challenge_screen.dart';
import 'package:si_learning/features/courses/presentation/screens/course_games_screen.dart';
import 'package:si_learning/features/courses/presentation/screens/course_learning_screen.dart';
import 'package:si_learning/features/dashboard/data/repositories/student_learning_repository.dart';
import 'package:si_learning/features/dashboard/domain/models/student_learning_data.dart';
import 'package:si_learning/features/dashboard/presentation/providers/student_learning_provider.dart';
import 'package:si_learning/features/dashboard/presentation/screens/student_games_screen.dart';

void main() {
  testWidgets('standalone arena is available without joining a course', (
    tester,
  ) async {
    var browseCount = 0;
    final dashboard = await _dashboard(enrolled: false);
    final provider = CourseLearningProvider(_FakeCourseLearningRepository());
    addTearDown(dashboard.dispose);
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      _app(
        dashboard,
        provider,
        StudentGamesScreen(onBrowseCourses: () => browseCount++),
      ),
    );

    expect(find.text('Programming Lab'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Main'), findsNWidgets(3));
    expect(find.text('Segera hadir'), findsNWidgets(3));
    await tester.ensureVisible(find.text('Jelajahi materi kursus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jelajahi materi kursus'));
    expect(browseCount, 1);
    expect(find.byType(BlockChallengeScreen), findsNothing);
  });

  testWidgets('course arena preserves solved missions on return', (
    tester,
  ) async {
    final dashboard = await _dashboard();
    final repository = _FakeCourseLearningRepository();
    final provider = CourseLearningProvider(repository);
    addTearDown(dashboard.dispose);
    addTearDown(provider.dispose);
    await provider.load('another-course');

    await tester.pumpWidget(
      _app(
        dashboard,
        provider,
        const CourseGamesScreen(enrollment: _enrollment),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('0 dari 1 misi selesai'), findsOneWidget);
    expect(find.text('Misi 1: Langkah pertama'), findsOneWidget);
    expect(find.text('Materi pertama'), findsNothing);
    expect(provider.content!.course['id'], 'another-course');

    await tester.tap(find.text('Mainkan'));
    await tester.pumpAndSettle();
    expect(find.byType(BlockChallengeScreen), findsOneWidget);
    final gameContext = tester.element(find.byType(BlockChallengeScreen));
    expect(gameContext.read<CourseLearningProvider>(), isNot(same(provider)));
    tester
        .widget<ActionChip>(
          find.widgetWithText(ActionChip, 'Maju satu langkah'),
        )
        .onPressed!();
    await tester.pump();
    await tester.tap(find.text('Jalankan susunan'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(repository.solved, isTrue);
    // The system back button also refreshes the persisted result.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('1 dari 1 misi selesai'), findsOneWidget);
    expect(find.text('Misi selesai'), findsOneWidget);
    expect(find.text('Main lagi'), findsOneWidget);
    expect(provider.content!.course['id'], 'another-course');
  });

  testWidgets('course games cannot load for a student without enrollment', (
    tester,
  ) async {
    final dashboard = await _dashboard(enrolled: false);
    final repository = _FakeCourseLearningRepository();
    final provider = CourseLearningProvider(repository);
    addTearDown(dashboard.dispose);
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      _app(
        dashboard,
        provider,
        const CourseGamesScreen(enrollment: _enrollment),
      ),
    );
    await tester.pumpAndSettle();

    expect(repository.loadedCourses, isEmpty);
    expect(
      find.text('Ikuti kursus ini di Jelajah Ilmu untuk membuka game.'),
      findsOneWidget,
    );
    expect(find.text('Mainkan'), findsNothing);
  });

  testWidgets('arena reports load errors and retries', (tester) async {
    final dashboard = await _dashboard();
    final repository = _FakeCourseLearningRepository()..failLoad = true;
    final provider = CourseLearningProvider(repository);
    addTearDown(dashboard.dispose);
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      _app(
        dashboard,
        provider,
        const CourseGamesScreen(enrollment: _enrollment),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Game gagal dimuat.'), findsOneWidget);
    repository.failLoad = false;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Misi 1: Langkah pertama'), findsOneWidget);
  });

  testWidgets('arena handles a course with no published games', (tester) async {
    final dashboard = await _dashboard();
    final repository = _FakeCourseLearningRepository()..hasGames = false;
    final provider = CourseLearningProvider(repository);
    addTearDown(dashboard.dispose);
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      _app(
        dashboard,
        provider,
        const CourseGamesScreen(enrollment: _enrollment),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Game untuk kursus ini belum tersedia. '
        'Kembali lagi setelah misi ditambahkan.',
      ),
      findsOneWidget,
    );
    expect(find.text('Mainkan'), findsNothing);
  });

  testWidgets('closing an arena during loading safely disposes its provider', (
    tester,
  ) async {
    final dashboard = await _dashboard();
    final pending = Completer<CourseLearningContent>();
    final repository = _FakeCourseLearningRepository()..pendingLoad = pending;
    final provider = CourseLearningProvider(repository);
    addTearDown(dashboard.dispose);
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      _app(
        dashboard,
        provider,
        Builder(
          builder: (context) => FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const CourseGamesScreen(enrollment: _enrollment),
              ),
            ),
            child: const Text('Buka arena kursus'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka arena kursus'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    pending.complete(_content('course-1'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('course learning contains lessons without embedded games', (
    tester,
  ) async {
    final dashboard = await _dashboard();
    final provider = CourseLearningProvider(_FakeCourseLearningRepository());
    addTearDown(dashboard.dispose);
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      _app(
        dashboard,
        provider,
        const CourseLearningScreen(
          course: Course(
            id: 'course-1',
            title: 'Dasar Pemrograman',
            slug: 'dasar-pemrograman',
            status: 'published',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Materi pertama'), findsWidgets);
    expect(find.text('Tantangan logika'), findsNothing);
    expect(find.text('Langkah pertama'), findsNothing);
  });
}

const _enrollment = StudentCourseEnrollment(
  courseId: 'course-1',
  courseTitle: 'Dasar Pemrograman',
  progressPercent: 0,
  enrolledAt: null,
);

Widget _app(
  StudentLearningProvider dashboard,
  CourseLearningProvider provider,
  Widget home,
) => MultiProvider(
  providers: [
    ChangeNotifierProvider.value(value: dashboard),
    ChangeNotifierProvider.value(value: provider),
  ],
  child: MaterialApp(home: Scaffold(body: home)),
);

Future<StudentLearningProvider> _dashboard({bool enrolled = true}) async {
  final provider = StudentLearningProvider(
    _FakeStudentLearningRepository(enrolled: enrolled),
  );
  await provider.loadDashboard();
  return provider;
}

class _FakeStudentLearningRepository implements StudentLearningRepository {
  _FakeStudentLearningRepository({required this.enrolled});
  final bool enrolled;

  @override
  Future<StudentLearningDashboardData> getDashboard() async => (
    enrollments: enrolled
        ? [
            {
              'course_id': 'course-1',
              'progress_percent': 0,
              'courses': {'title': 'Dasar Pemrograman'},
            },
          ]
        : <Map<String, dynamic>>[],
    activities: <Map<String, dynamic>>[],
  );

  @override
  Future<void> enroll(String courseId) async {}
}

class _FakeCourseLearningRepository implements CourseLearningRepository {
  bool solved = false;
  bool failLoad = false;
  bool hasGames = true;
  Completer<CourseLearningContent>? pendingLoad;
  final List<String> loadedCourses = [];

  @override
  Future<CourseLearningContent> loadStudentCourse(String courseId) async {
    loadedCourses.add(courseId);
    if (pendingLoad != null) return pendingLoad!.future;
    if (failLoad) throw Exception('Game gagal dimuat.');
    return _content(courseId, solved: solved, hasGames: hasGames);
  }

  @override
  Future<Map<String, dynamic>> submitChallenge({
    required String challengeId,
    required List<String> blocks,
  }) async {
    solved = blocks.join(',') == 'move_forward';
    return {'is_correct': solved, 'python_code': 'move_forward()'};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CourseLearningContent _content(
  String courseId, {
  bool solved = false,
  bool hasGames = true,
}) => CourseLearningContent.fromMap({
  'course': {'id': courseId},
  'lessons': [
    {'id': 'lesson-1', 'title': 'Materi pertama'},
  ],
  'challenges': hasGames
      ? [
          {
            'id': 'challenge-1',
            'title': 'Langkah pertama',
            'description': 'Bantu robot maju satu langkah.',
            'available_blocks': ['move_forward'],
            'game_board': {
              'size': 3,
              'start': {'x': 0, 'y': 2, 'direction': 0},
              'goal': {'x': 0, 'y': 1},
              'is_valid': true,
            },
          },
        ]
      : [],
  'completed_lessons': [],
  'challenge_attempts': solved
      ? [
          {'challenge_id': 'challenge-1', 'is_correct': true},
        ]
      : [],
});
