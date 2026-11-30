import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/dashboard/presentation/screens/student_games_screen.dart';
import 'package:si_learning/features/games/data/arena_quiz_repository.dart';
import 'package:si_learning/features/games/domain/arena_quiz.dart';
import 'package:si_learning/features/games/presentation/screens/arena_quiz_screen.dart';
import 'package:si_learning/features/games/presentation/screens/uiux_studio_screen.dart';

void main() {
  Future<void> open(
    WidgetTester tester,
    _FakeQuizRepository repository, {
    String category = 'database',
  }) async {
    await tester.binding.setSurfaceSize(const Size(1100, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: ArenaQuizScreen(category: category, repository: repository),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'three scenario categories open playable quizzes from the dashboard',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final category in ArenaQuizCategory.values) {
        if (category.id == 'database' || category.id == 'uiux') {
          continue; // SQL and UIUX have dedicated simulators.
        }
        final repository = _FakeQuizRepository()
          ..questionList = [_question(category: category.id)];
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(category.id),
            home: Scaffold(
              body: StudentGamesScreen(
                onBrowseCourses: () {},
                quizRepository: repository,
              ),
            ),
          ),
        );
        final title = category.id == 'security'
            ? 'Cybersecurity'
            : category.title;
        await _tap(tester, title);
        await tester.pumpAndSettle();
        expect(find.byType(ArenaQuizScreen), findsOneWidget);
        expect(
          tester.widget<ArenaQuizScreen>(find.byType(ArenaQuizScreen)).category,
          category.id,
        );
        expect(find.text('Total XP kategori: 0'), findsOneWidget);
        expect(find.text('Periksa jawaban'), findsOneWidget);
      }
    },
  );

  testWidgets('UIUX opens its dedicated studio route from the dashboard', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final observer = _RouteObserver();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        home: Scaffold(
          body: StudentGamesScreen(
            onBrowseCourses: () {},
            quizRepository: _FakeQuizRepository(),
          ),
        ),
      ),
    );
    final categoryCard = find.byKey(const ValueKey('arena-category-uiux'));
    await tester.ensureVisible(categoryCard);
    await tester.pumpAndSettle();
    await tester.tap(categoryCard);

    // The studio's repository-backed content is covered by its focused tests.
    final route = observer.latest! as MaterialPageRoute<void>;
    final destination = route.builder(
      tester.element(find.byType(StudentGamesScreen)),
    );
    expect(destination, isA<UiUxStudioScreen>());
    route.navigator!.removeRoute(route);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'listing renders the case without exposing its answer or explanation',
    (tester) async {
      final repository = _FakeQuizRepository()
        ..questionList = [
          _question(
            correctIndex: 1,
            explanation: 'Pembahasan privat dari listing.',
          ),
        ];
      await open(tester, repository);
      expect(
        find.text('Bagaimana menjaga relasi data siswa dan kursus?'),
        findsOneWidget,
      );
      expect(find.text('Pembahasan privat dari listing.'), findsNothing);
      expect(find.textContaining('Jawaban yang tepat:'), findsNothing);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Periksa jawaban'),
            )
            .onPressed,
        isNull,
      );
      expect(find.byType(RadioListTile<int>), findsNWidgets(2));
    },
  );

  testWidgets(
    'wrong answer gets server feedback and a correct retry earns persisted XP',
    (tester) async {
      final repository = _FakeQuizRepository();
      await open(tester, repository);
      await _tap(tester, 'A. Abaikan relasi');
      await _tap(tester, 'Periksa jawaban');
      await tester.pumpAndSettle();
      expect(
        find.text('Belum tepat. Pelajari penjelasan lalu coba lagi.'),
        findsOneWidget,
      );
      expect(
        find.text('Foreign key menjaga integritas relasi antartabel.'),
        findsOneWidget,
      );
      expect(
        find.text('Jawaban yang tepat: B. Gunakan foreign key'),
        findsOneWidget,
      );
      expect(find.text('Total XP kategori: 0'), findsOneWidget);
      expect(repository.savedProgress, isEmpty);
      await _tap(tester, 'B. Gunakan foreign key');
      await _tap(tester, 'Periksa jawaban');
      await tester.pumpAndSettle();
      expect(find.text('Jawaban tepat! +30 XP'), findsOneWidget);
      expect(find.text('Total XP kategori: 30'), findsOneWidget);
      expect(find.text('1 dari 1 misi selesai'), findsOneWidget);
      expect(repository.savedProgress, hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(
          home: ArenaQuizScreen(category: 'database', repository: repository),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Total XP kategori: 30'), findsOneWidget);
      expect(find.text('1 dari 1 misi selesai'), findsOneWidget);
      expect(
        find.text('Foreign key menjaga integritas relasi antartabel.'),
        findsNothing,
      );
    },
  );

  testWidgets('network retry preserves the selected answer', (tester) async {
    final repository = _FakeQuizRepository()..failSubmit = true;
    await open(tester, repository);
    await _tap(tester, 'B. Gunakan foreign key');
    await _tap(tester, 'Periksa jawaban');
    await tester.pumpAndSettle();
    expect(find.textContaining('Pilihanmu tetap tersimpan.'), findsOneWidget);
    expect(
      tester.widget<RadioGroup<int>>(find.byType(RadioGroup<int>)).groupValue,
      1,
    );
    repository.failSubmit = false;
    await _tap(tester, 'Coba kirim lagi');
    await tester.pumpAndSettle();
    expect(repository.submittedChoices, [1, 1]);
    expect(find.text('Total XP kategori: 30'), findsOneWidget);
  });

  testWidgets(
    'grading locks answer changes, mission changes, reload and duplicate submits',
    (tester) async {
      final repository = _FakeQuizRepository()
        ..questionList = [_question(), _question(id: 'question-2', level: 2)]
        ..pendingSubmit = Completer<Map<String, dynamic>>();
      await open(tester, repository);
      await _tap(tester, 'B. Gunakan foreign key');
      await _tap(tester, 'Periksa jawaban');
      expect(find.text('Memeriksa...'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Memeriksa...'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is IconButton && widget.tooltip == 'Muat ulang misi',
              ),
            )
            .onPressed,
        isNull,
      );
      for (final radio in tester.widgetList<RadioListTile<int>>(
        find.byType(RadioListTile<int>),
      )) {
        expect(radio.enabled, isFalse);
      }
      for (final chip in tester.widgetList<ChoiceChip>(
        find.byType(ChoiceChip),
      )) {
        expect(chip.onSelected, isNull);
      }
      expect(repository.submittedChoices, [1]);
      repository.pendingSubmit!.complete(_correctResult());
      await tester.pumpAndSettle();
      expect(find.text('Jawaban tepat! +30 XP'), findsOneWidget);
    },
  );

  testWidgets(
    'first unfinished mission, next mission and replay preserve earned XP',
    (tester) async {
      final repository = _FakeQuizRepository()
        ..questionList = [
          _question(),
          _question(id: 'question-2', level: 2),
          _question(id: 'question-3', level: 3),
        ]
        ..savedProgress = [_progress()];
      await open(tester, repository);
      expect(
        tester
            .widget<ChoiceChip>(
              find.widgetWithText(ChoiceChip, 'Level 2: Relasi data · 30 XP'),
            )
            .selected,
        isTrue,
      );
      await _tap(tester, 'B. Gunakan foreign key');
      await _tap(tester, 'Periksa jawaban');
      await tester.pumpAndSettle();
      expect(find.text('Total XP kategori: 60'), findsOneWidget);
      await _tap(tester, 'Ulangi misi');
      expect(
        tester.widget<RadioGroup<int>>(find.byType(RadioGroup<int>)).groupValue,
        isNull,
      );
      await _tap(tester, 'B. Gunakan foreign key');
      await _tap(tester, 'Periksa jawaban');
      await tester.pumpAndSettle();
      expect(find.text('Total XP kategori: 60'), findsOneWidget);
      expect(
        find.text(
          'Jawaban tepat! Progres tersimpan; XP misi sudah diperoleh sebelumnya.',
        ),
        findsOneWidget,
      );
      await _tap(tester, 'Misi berikutnya');
      expect(
        tester
            .widget<ChoiceChip>(
              find.widgetWithText(ChoiceChip, 'Level 3: Relasi data · 30 XP'),
            )
            .selected,
        isTrue,
      );
      expect(
        tester.widget<RadioGroup<int>>(find.byType(RadioGroup<int>)).groupValue,
        isNull,
      );
    },
  );

  testWidgets('historical awards survive later edits to the question reward', (
    tester,
  ) async {
    final repository = _FakeQuizRepository()
      ..questionList = [_question(xp: 100)]
      ..savedProgress = [_progress()];
    await open(tester, repository);
    expect(find.text('Total XP kategori: 30'), findsOneWidget);
    expect(find.text('Level 1: Relasi data · 100 XP'), findsOneWidget);
  });

  testWidgets(
    'load failures retry and an empty category can refresh new missions',
    (tester) async {
      final repository = _FakeQuizRepository()..failLoad = true;
      await open(tester, repository);
      expect(
        find.text('Misi belum dapat dimuat. Periksa koneksi lalu coba lagi.'),
        findsOneWidget,
      );
      repository.failLoad = false;
      repository.questionList = [];
      await _tap(tester, 'Coba lagi');
      await tester.pumpAndSettle();
      expect(
        find.text('Belum ada misi yang dipublikasikan untuk kategori ini.'),
        findsOneWidget,
      );
      repository.questionList = [_question()];
      await _tap(tester, 'Periksa misi baru');
      await tester.pumpAndSettle();
      expect(find.text('Total XP kategori: 0'), findsOneWidget);
    },
  );

  testWidgets(
    'closing during loading or grading does not update disposed state',
    (tester) async {
      final repository = _FakeQuizRepository()
        ..pendingQuestions = Completer<List<ArenaQuizQuestion>>();
      await tester.pumpWidget(
        MaterialApp(
          home: ArenaQuizScreen(category: 'database', repository: repository),
        ),
      );
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());
      repository.pendingQuestions!.complete([_question()]);
      await tester.pump();
      expect(tester.takeException(), isNull);
      repository.pendingQuestions = null;
      repository.pendingSubmit = Completer<Map<String, dynamic>>();
      await open(tester, repository);
      await _tap(tester, 'B. Gunakan foreign key');
      await _tap(tester, 'Periksa jawaban');
      await tester.pumpWidget(const SizedBox.shrink());
      repository.pendingSubmit!.complete(_correctResult());
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('scenario and long answer options fit a narrow phone', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _FakeQuizRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: ArenaQuizScreen(category: 'database', repository: repository),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('B. Gunakan foreign key'),
      280,
      scrollable: find.byType(Scrollable).first,
    );
    await _tap(tester, 'B. Gunakan foreign key');
    await _tap(tester, 'Periksa jawaban');
    await tester.pumpAndSettle();
    expect(find.text('Jawaban tepat! +30 XP'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pump();
}

ArenaQuizQuestion _question({
  String id = 'question-1',
  String category = 'database',
  int level = 1,
  int xp = 30,
  int? correctIndex,
  String explanation = '',
}) => ArenaQuizQuestion(
  id: id,
  category: category,
  title: 'Relasi data',
  prompt: 'Bagaimana menjaga relasi data siswa dan kursus?',
  options: const ['Abaikan relasi', 'Gunakan foreign key'],
  correctIndex: correctIndex,
  explanation: explanation,
  level: level,
  xp: xp,
  published: true,
);

ArenaQuizProgress _progress({
  String questionId = 'question-1',
  String category = 'database',
  int xp = 30,
}) => ArenaQuizProgress(
  userId: 'student-1',
  questionId: questionId,
  completedAt: DateTime.utc(2026, 10, 25),
  xpAwarded: xp,
  category: category,
);

Map<String, dynamic> _correctResult() => {
  'correct': true,
  'correct_index': 1,
  'explanation': 'Foreign key menjaga integritas relasi antartabel.',
  'first_completion': true,
  'xp_awarded': 30,
  'total_xp': 30,
};

class _RouteObserver extends NavigatorObserver {
  Route<dynamic>? latest;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    latest = route;
  }
}

class _FakeQuizRepository implements ArenaQuizRepository {
  List<ArenaQuizQuestion> questionList = [_question()];
  List<ArenaQuizProgress> savedProgress = [];
  final List<int> submittedChoices = [];
  bool failLoad = false, failSubmit = false;
  Completer<List<ArenaQuizQuestion>>? pendingQuestions;
  Completer<Map<String, dynamic>>? pendingSubmit;

  @override
  Future<List<ArenaQuizQuestion>> questions(
    String category, {
    bool admin = false,
  }) async {
    if (pendingQuestions != null) return pendingQuestions!.future;
    if (failLoad) throw StateError('Network unavailable');
    return questionList
        .where((question) => question.category == category)
        .toList();
  }

  @override
  Future<List<ArenaQuizProgress>> progress(
    String category, {
    bool admin = false,
  }) async => savedProgress.where((row) => row.category == category).toList();

  @override
  Future<Map<String, dynamic>> submit(String questionId, int choice) async {
    submittedChoices.add(choice);
    if (failSubmit) throw StateError('Network unavailable');
    if (pendingSubmit != null) return pendingSubmit!.future;
    final question = questionList.firstWhere(
      (question) => question.id == questionId,
    );
    final correct = choice == 1;
    final first = !savedProgress.any((row) => row.questionId == questionId);
    if (correct && first) {
      savedProgress.add(
        _progress(
          questionId: questionId,
          category: question.category,
          xp: question.xp,
        ),
      );
    }
    return {
      'correct': correct,
      'correct_index': 1,
      'explanation': 'Foreign key menjaga integritas relasi antartabel.',
      'first_completion': correct && first,
      'xp_awarded': correct && first ? question.xp : 0,
      'total_xp': savedProgress
          .where((row) => row.category == question.category)
          .fold<int>(0, (total, row) => total + row.xpAwarded),
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
