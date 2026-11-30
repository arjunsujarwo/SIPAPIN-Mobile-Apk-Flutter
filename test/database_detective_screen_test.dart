import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/data/database_game_repository.dart';
import 'package:si_learning/features/games/domain/database_game_models.dart';
import 'package:si_learning/features/games/presentation/screens/database_detective_screen.dart';
import 'package:si_learning/features/games/presentation/widgets/arena_branding.dart';

void main() {
  testWidgets('malformed SQL shows local feedback without saving or retrying', (
    tester,
  ) async {
    final repository = _DatabaseRepository()..failSave = true;
    await _open(tester, repository);
    await _query(tester, 'SELECT nama pelanggan;');

    expect(repository.submissions, 0);
    expect(find.text('Perbaiki query'), findsOneWidget);
    expect(find.textContaining('Sintaks belum dikenali.'), findsOneWidget);
    expect(find.byKey(const ValueKey('database-retry-save')), findsNothing);
    expect(find.textContaining('progres belum tersimpan'), findsNothing);
    expect(find.text('Total XP: 0'), findsOneWidget);
    expect(find.text('0 dari 2 kasus selesai'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('valid wrong SQL still uses the saved server verdict', (
    tester,
  ) async {
    final repository = _DatabaseRepository();
    await _open(tester, repository);
    await _query(tester, "SELECT nama FROM pelanggan WHERE nama = 'Budi';");

    expect(repository.submissions, 1);
    expect(find.text('Hasil belum sesuai'), findsOneWidget);
    expect(find.text('Periksa kembali query.'), findsOneWidget);
    expect(find.text('Total XP: 0'), findsOneWidget);
    expect(find.text('0 dari 2 kasus selesai'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('uses published missions and displays only saved server XP', (
    tester,
  ) async {
    final repository = _DatabaseRepository()..awardXp = 11;
    await _open(tester, repository);
    expect(
      tester.widget<ArenaMascot>(find.byType(ArenaMascot)).categoryId,
      'database',
    );
    await _query(tester, 'SELECT nama FROM pelanggan;');
    expect(repository.submissions, 1);
    expect(repository.lastQuery, 'SELECT nama FROM pelanggan;');
    expect(find.text('Total XP: 11'), findsOneWidget);
    expect(
      find.text('Progres tersimpan. +11 XP untuk penyelesaian pertama.'),
      findsOneWidget,
    );

    await _query(tester, 'SELECT nama FROM pelanggan;');
    expect(repository.submissions, 2);
    expect(find.text('Total XP: 11'), findsOneWidget);
    expect(
      find.text('Progres tersimpan. Mengulang kasus tidak menambah XP.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'failed saving keeps the attempted query and retries without running it again',
    (tester) async {
      final repository = _DatabaseRepository()..failSave = true;
      await _open(tester, repository);
      await _query(tester, 'SELECT nama FROM pelanggan;');
      expect(find.text('Total XP: 0'), findsOneWidget);
      expect(find.text('Kasus berikutnya'), findsNothing);
      expect(find.text('Hasil simulasi'), findsOneWidget);
      expect(find.text('Progres dan XP belum tersimpan.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('database-query-editor')),
        'SELECT tidak_ada FROM pelanggan;',
      );
      repository.failSave = false;
      await _tap(tester, find.byKey(const ValueKey('database-retry-save')));
      expect(repository.submissions, 2);
      expect(repository.lastQuery, 'SELECT nama FROM pelanggan;');
      expect(find.text('Total XP: 25'), findsOneWidget);
      expect(find.text('Kasus berikutnya'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'current server grading remains separate from historical completion',
    (tester) async {
      final repository = _DatabaseRepository()
        ..saved['first'] = const DatabasePlayerProgress(
          missionId: 'first',
          completed: true,
          score: 100,
          stars: 3,
          attempts: 1,
          xpAwarded: 25,
        )
        ..currentResult = {
          'correct': false,
          'score': 0,
          'stars': 0,
          'feedback': 'Hasil query belum sesuai aturan misi terbaru.',
          'columns': <String>[],
          'rows': <Map<String, Object?>>[],
        };
      // Reopen a completed case explicitly; the second case is selected first.
      await _open(tester, repository);
      await _tap(tester, find.text('Kasus 1'));
      await _query(tester, 'SELECT nama FROM pelanggan;');
      expect(find.text('Hasil belum sesuai'), findsOneWidget);
      expect(find.text('0/100'), findsOneWidget);
      expect(
        find.text('Hasil query belum sesuai aturan misi terbaru.'),
        findsOneWidget,
      );
      expect(find.text('Total XP: 25'), findsOneWidget);
      expect(find.text('1 dari 2 kasus selesai'), findsOneWidget);
      expect(find.text('Kasus terpecahkan'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('saving disables duplicate submission and mission switching', (
    tester,
  ) async {
    final repository = _DatabaseRepository()
      ..saved['first'] = const DatabasePlayerProgress(
        missionId: 'first',
        completed: true,
        score: 100,
        stars: 3,
        attempts: 1,
        xpAwarded: 25,
      );
    final pending = Completer<DatabasePlayerProgress>();
    repository.pendingSave = pending;
    await _open(tester, repository);
    await _tap(tester, find.text('Kasus 1'));
    await tester.enterText(
      find.byKey(const ValueKey('database-query-editor')),
      'SELECT nama FROM pelanggan;',
    );
    final run = find.byKey(const ValueKey('database-run-query'));
    await tester.ensureVisible(run);
    await tester.pumpAndSettle();
    await tester.tap(run);
    await tester.pump();
    expect(tester.widget<FilledButton>(run).onPressed, isNull);
    expect(repository.submissions, 1);
    // Both cases are unlocked, so this checks the save guard rather than a lock.
    await tester.ensureVisible(find.text('Kasus 2'));
    await tester.pump();
    final secondCase = find.ancestor(
      of: find.text('Kasus 2'),
      matching: find.byType(InkWell),
    );
    expect(tester.widget<InkWell>(secondCase).onTap, isNull);
    await tester.tap(find.text('Kasus 2'));
    await tester.pump();
    expect(find.text('Kasus kedua'), findsNothing);
    pending.complete(
      const DatabasePlayerProgress(
        missionId: 'first',
        completed: true,
        score: 100,
        stars: 3,
        attempts: 1,
        xpAwarded: 25,
        lastResult: {
          'correct': true,
          'score': 100,
          'stars': 3,
          'feedback': 'Jawaban benar.',
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Total XP: 25'), findsOneWidget);
    expect(repository.submissions, 1);
    expect(find.text('Kasus kedua'), findsNothing);
    expect(tester.widget<InkWell>(secondCase).onTap, isNotNull);
    await _tap(tester, find.text('Kasus 2'));
    expect(find.text('Kasus kedua'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('load errors retry and newly published missions can refresh', (
    tester,
  ) async {
    final repository = _DatabaseRepository()..failLoad = true;
    await _open(tester, repository);
    expect(find.text('Misi belum dapat dimuat'), findsOneWidget);
    repository.failLoad = false;
    repository.missions = [];
    await _tap(tester, find.text('Coba lagi'));
    expect(find.text('Belum ada misi'), findsOneWidget);
    repository.missions = [_mission('first', 1)];
    await _tap(tester, find.text('Periksa misi baru'));
    expect(find.byKey(const ValueKey('database-query-editor')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('database arena stays usable at 320 pixels and larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _open(tester, _DatabaseRepository());
    await _query(tester, 'SELECT nama FROM pelanggan;');
    final scroll = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(const ValueKey('database-detective-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    scroll.position.jumpTo(0);
    await tester.pump();
    while (scroll.position.pixels < scroll.position.maxScrollExtent) {
      scroll.position.jumpTo(
        (scroll.position.pixels + 400).clamp(
          0,
          scroll.position.maxScrollExtent,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  });
}

Future<void> _open(WidgetTester tester, _DatabaseRepository repository) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(platform: TargetPlatform.windows),
      home: DatabaseDetectiveScreen(repository: repository),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _query(WidgetTester tester, String query) async {
  final editor = find.byKey(const ValueKey('database-query-editor'));
  await tester.ensureVisible(editor);
  await tester.pumpAndSettle();
  await tester.enterText(editor, query);
  await _tap(tester, find.byKey(const ValueKey('database-run-query')));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  final result = find.byKey(const ValueKey('arena-result-close'));
  if (result.evaluate().isNotEmpty) {
    await tester.tap(result);
    await tester.pumpAndSettle();
  }
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

DatabaseMission _mission(String id, int order) => DatabaseMission(
  id: id,
  title: order == 1 ? 'Temukan nama pelanggan' : 'Kasus kedua',
  description: 'Gunakan tabel pelanggan untuk mengenali kolom dan baris.',
  objective: 'Tampilkan kolom nama dari seluruh pelanggan.',
  difficulty: 'beginner',
  curriculumOrder: order,
  xpReward: 25,
  tables: const [
    DatabaseTable(
      name: 'pelanggan',
      columns: ['nama'],
      rows: [
        {'nama': 'Ayu'},
      ],
    ),
  ],
  expectedResult: const DatabaseExpectedResult(
    columns: ['nama'],
    rows: [
      {'nama': 'Ayu'},
    ],
    orderMatters: false,
  ),
  allowedConcepts: const ['SELECT'],
  hints: const ['Pilih kolom nama dari tabel pelanggan.'],
);

class _DatabaseRepository implements DatabaseGameRepository {
  List<DatabaseMission> missions = [
    _mission('first', 1),
    _mission('second', 2),
  ];
  final saved = <String, DatabasePlayerProgress>{};
  bool failLoad = false;
  bool failSave = false;
  int submissions = 0;
  int awardXp = 25;
  String? lastQuery;
  Map<String, dynamic>? currentResult;
  Completer<DatabasePlayerProgress>? pendingSave;

  @override
  Future<List<DatabaseMission>> getPublishedMissions() async {
    if (failLoad) throw StateError('Koneksi terputus.');
    return [...missions];
  }

  @override
  Future<List<DatabasePlayerProgress>> getProgress() async =>
      saved.values.toList();

  @override
  Future<DatabasePlayerProgress> submitProgress({
    required String missionId,
    required bool completed,
    required int score,
    required int stars,
    required int xpAwarded,
    required Map<String, dynamic> bestResult,
  }) async {
    submissions++;
    lastQuery = bestResult['query'] as String?;
    if (failSave) throw StateError('Penyimpanan terputus.');
    if (pendingSave != null) {
      final progress = await pendingSave!.future;
      saved[missionId] = progress;
      return progress;
    }
    final current =
        currentResult ??
        {
          'correct': completed,
          'score': score,
          'stars': stars,
          'feedback': completed ? 'Jawaban benar.' : 'Periksa kembali query.',
          'columns': bestResult['columns'],
          'rows': bestResult['rows'],
        };
    final correct = current['correct'] == true;
    final previous = saved[missionId];
    final progress = DatabasePlayerProgress(
      missionId: missionId,
      completed: correct || previous?.completed == true,
      score: previous?.score ?? (current['score'] as num).toInt(),
      stars: previous?.stars ?? (current['stars'] as num).toInt(),
      attempts: (previous?.attempts ?? 0) + 1,
      xpAwarded: previous?.xpAwarded ?? (correct ? awardXp : 0),
      lastResult: current,
    );
    saved[missionId] = progress;
    return progress;
  }
}
