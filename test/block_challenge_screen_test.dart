import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:si_learning/features/courses/data/repositories/course_learning_repository.dart';
import 'package:si_learning/features/courses/domain/models/course_learning_content.dart';
import 'package:si_learning/features/courses/presentation/providers/course_learning_provider.dart';
import 'package:si_learning/features/courses/presentation/screens/block_challenge_screen.dart';

void main() {
  testWidgets(
    'checks ordered blocks and displays generated Python on success',
    (tester) async {
      final provider = CourseLearningProvider(_FakeCourseLearningRepository());
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            home: BlockChallengeScreen(
              courseId: 'course-1',
              challenge: _challenge,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      tester
          .widget<ActionChip>(
            find.widgetWithText(ActionChip, 'Maju satu langkah'),
          )
          .onPressed!();
      tester
          .widget<ActionChip>(find.widgetWithText(ActionChip, 'Belok kanan'))
          .onPressed!();
      await tester.pump();
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Jalankan susunan'),
          )
          .onPressed!();
      await tester.pump(const Duration(milliseconds: 1000));
      await tester.pumpAndSettle();

      expect(
        find.text('Benar! Susunan blok berhasil menyelesaikan tantangan.'),
        findsOneWidget,
      );
      expect(
        find.text('Sampai tujuan! Programmu berhasil dijalankan.'),
        findsOneWidget,
      );
      expect(find.text('move_forward()\nturn_right()'), findsOneWidget);
    },
  );

  testWidgets('renders the game stage and block palette in a desktop window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1263, 708);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = CourseLearningProvider(_FakeCourseLearningRepository());
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          home: BlockChallengeScreen(
            courseId: 'course-1',
            challenge: _challenge,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Studio coding'), findsOneWidget);
    expect(find.text('MISI LOGIKA'), findsOneWidget);
    expect(find.text('Bantu robot mencapai finish'), findsOneWidget);
    expect(find.byType(ActionChip), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'shows retry feedback and does not display code for wrong order',
    (tester) async {
      final provider = CourseLearningProvider(
        _FakeCourseLearningRepository(correct: false),
      );
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            home: BlockChallengeScreen(
              courseId: 'course-1',
              challenge: _challenge,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      tester
          .widget<ActionChip>(find.widgetWithText(ActionChip, 'Belok kanan'))
          .onPressed!();
      await tester.pump();
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Jalankan susunan'),
          )
          .onPressed!();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(
        find.text('Belum tepat. Coba periksa kembali urutan blokmu.'),
        findsOneWidget,
      );
      expect(find.text('HASIL KODE PYTHON'), findsNothing);
    },
  );

  testWidgets(
    'shows default blocks when a challenge has no palette configured',
    (tester) async {
      final provider = CourseLearningProvider(_FakeCourseLearningRepository());
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            home: BlockChallengeScreen(
              courseId: 'course-1',
              challenge: BlockChallenge(
                id: 'challenge-empty',
                title: 'Tantangan tanpa blok',
                description: 'Tambahkan blok ke tantangan.',
                availableBlocks: const [],
                sortOrder: 1,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bantu robot mencapai finish'), findsOneWidget);
      expect(
        find.textContaining('Blok dasar ditampilkan karena tantangan'),
        findsOneWidget,
      );
      expect(find.byType(ActionChip), findsNWidgets(4));
    },
  );
}

const _challenge = BlockChallenge(
  id: 'challenge-1',
  title: 'Menuju tujuan',
  description: 'Bergerak maju lalu belok kanan.',
  availableBlocks: ['move_forward', 'turn_right'],
  solutionBlocks: ['move_forward', 'turn_right'],
  sortOrder: 1,
  gameBoard: BlockGameBoard(
    startX: 0,
    startY: 6,
    startDirection: 0,
    goalX: 0,
    goalY: 5,
    isValid: true,
  ),
);

class _FakeCourseLearningRepository implements CourseLearningRepository {
  _FakeCourseLearningRepository({this.correct = true});

  final bool correct;

  @override
  Future<CourseLearningContent> loadStudentCourse(String courseId) async =>
      const CourseLearningContent(
        course: {},
        lessons: [],
        challenges: [],
        completedLessonIds: {},
        solvedChallengeIds: {},
      );

  @override
  Future<Map<String, dynamic>> submitChallenge({
    required String challengeId,
    required List<String> blocks,
  }) async => {
    'is_correct': correct && blocks.join(',') == 'move_forward,turn_right',
    'python_code': correct && blocks.join(',') == 'move_forward,turn_right'
        ? 'move_forward()\nturn_right()'
        : null,
  };

  @override
  Future<Map<String, dynamic>> completeLesson(String lessonId) async => {};

  @override
  Future<Map<String, dynamic>> loadAdminContent(String courseId) async => {};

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
  }) async {}
}
