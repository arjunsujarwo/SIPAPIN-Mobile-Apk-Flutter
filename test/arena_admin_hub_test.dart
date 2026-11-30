import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/data/arena_quiz_repository.dart';
import 'package:si_learning/features/games/domain/arena_quiz.dart';
import 'package:si_learning/features/games/presentation/screens/arena_admin_screen.dart';
import 'package:si_learning/features/games/presentation/screens/arena_game_coming_soon_screen.dart';
import 'package:si_learning/features/games/presentation/screens/uiux_mission_admin_screen.dart';

const _topicArenas = <({String id, String title})>[
  (id: 'uiux', title: 'UI/UX Design Studio'),
  (id: 'analyst', title: 'System Analyst Lab'),
  (id: 'security', title: 'Cyber Defense Lab'),
  (id: 'analytics', title: 'Data Insight Lab'),
];

void main() {
  for (final category in _topicArenas.where((arena) => arena.id != 'uiux')) {
    testWidgets('admin hub opens ${category.id} coming soon preview', (
      tester,
    ) async {
      final repository = _HubQuizRepository();
      await _openHub(tester, repository: repository);
      final categoryCard = find.text(category.title);
      await _reveal(tester, categoryCard);
      await tester.tap(categoryCard);
      await tester.pumpAndSettle();

      expect(find.byType(ArenaGameComingSoonScreen), findsOneWidget);
      expect(find.text('COMING SOON'), findsWidgets);
      expect(repository.questionCategories, isEmpty);
      expect(repository.reportCategories, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('UIUX opens its dedicated mission admin route', (tester) async {
    final observer = _RouteObserver();
    final repository = _HubQuizRepository();
    await _openHub(tester, repository: repository, observer: observer);
    final categoryCard = find.text('UI/UX Design Studio');
    await _reveal(tester, categoryCard);
    await tester.tap(categoryCard);

    // Inspect route selection before mounting its live database integration.
    final route = observer.latest! as MaterialPageRoute<void>;
    final destination = route.builder(
      tester.element(find.byType(ArenaAdminScreen)),
    );
    expect(destination, isA<UiUxMissionAdminScreen>());
    expect(repository.questionCategories, isEmpty);
    expect(repository.reportCategories, isEmpty);
    route.navigator!.removeRoute(route);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('all topic arenas are available on the admin hub', (
    tester,
  ) async {
    await _openHub(tester);
    for (final category in _topicArenas) {
      await _reveal(tester, find.text(category.title));
      expect(find.text(category.title).hitTestable(), findsOneWidget);
    }
    expect(find.textContaining('Belum dikembangkan'), findsNothing);
    expect(find.textContaining('4 arena berikutnya'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin hub supports 320 pixels with larger text', (tester) async {
    await _openHub(tester, size: const Size(320, 720), textScale: 1.6);
    expect(tester.takeException(), isNull);
    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    while (scrollable.position.pixels < scrollable.position.maxScrollExtent) {
      scrollable.position.jumpTo(
        (scrollable.position.pixels + 450).clamp(
          0,
          scrollable.position.maxScrollExtent,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    expect(find.text('Data Insight Lab').hitTestable(), findsOneWidget);
  });
}

Future<void> _openHub(
  WidgetTester tester, {
  _HubQuizRepository? repository,
  Size size = const Size(1200, 1800),
  double textScale = 1,
  NavigatorObserver? observer,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      navigatorObservers: [?observer],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: ArenaAdminScreen(
        quizRepository: repository ?? _HubQuizRepository(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _reveal(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

class _RouteObserver extends NavigatorObserver {
  Route<dynamic>? latest;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    latest = route;
  }
}

class _HubQuizRepository implements ArenaQuizRepository {
  final questionCategories = <String>[];
  final reportCategories = <String>[];
  bool adminQuestions = false;
  bool adminReports = false;

  @override
  Future<List<ArenaQuizQuestion>> questions(
    String category, {
    bool admin = false,
  }) async {
    questionCategories.add(category);
    adminQuestions = admin;
    return [
      ArenaQuizQuestion(
        id: 'question-$category',
        category: category,
        title: 'Skenario $category',
        prompt: 'Pilih keputusan yang paling sesuai untuk pengguna.',
        options: const [
          'Evaluasi kebutuhan pengguna',
          'Abaikan masukan pengguna',
        ],
        correctIndex: 0,
        explanation: 'Kebutuhan pengguna menjadi dasar keputusan.',
        level: 1,
        xp: 20,
        published: true,
      ),
    ];
  }

  @override
  Future<List<ArenaQuizProgress>> progress(
    String category, {
    bool admin = false,
  }) async {
    reportCategories.add(category);
    adminReports = admin;
    return [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
