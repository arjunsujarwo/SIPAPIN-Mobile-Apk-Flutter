import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/data/uiux_game_repository.dart';
import 'package:si_learning/features/games/domain/uiux_game_models.dart';
import 'package:si_learning/features/games/presentation/screens/uiux_studio_screen.dart';

void main() {
  testWidgets('Android mission shows guidance and a saved result dialog', (
    tester,
  ) async {
    final repository = _StudioRepository();
    await _open(tester, repository, android: true);
    await _findAllIssues(tester);
    await _tap(tester, find.text('Kirim Review'));
    expect(find.byKey(const ValueKey('arena-result-close')), findsOneWidget);
    expect(repository.results, hasLength(1));
    await _tap(tester, find.byKey(const ValueKey('arena-result-close')));
    expect(find.text('Mission Selesai!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('priority order survives resizing and reorders both directions', (
    tester,
  ) async {
    final repository = _StudioRepository();
    await _open(tester, repository);
    await _findAllIssues(tester);

    var list = tester.widget<ReorderableListView>(
      find.byType(ReorderableListView),
    );
    expect(list.buildDefaultDragHandles, isFalse);
    expect(find.byType(ReorderableDragStartListener), findsNWidgets(3));
    list.onReorderItem!(0, 2);
    await tester.pumpAndSettle();
    expect(_order(tester), ['help-issue', 'button-issue', 'title-issue']);

    for (final width in [919.0, 920.0, 700.0, 1280.0]) {
      tester.view.physicalSize = Size(width, 2200);
      await tester.pumpAndSettle();
      expect(_order(tester), ['help-issue', 'button-issue', 'title-issue']);
      expect(tester.takeException(), isNull);
    }

    list = tester.widget<ReorderableListView>(find.byType(ReorderableListView));
    list.onReorderItem!(2, 0);
    await tester.pumpAndSettle();
    expect(_order(tester), ['title-issue', 'help-issue', 'button-issue']);
    await _tap(tester, find.text('Kirim Review'));
    expect(repository.results.single['priority_order'], [
      'title-issue',
      'help-issue',
      'button-issue',
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'saving locks result actions and prevents duplicate submissions',
    (tester) async {
      final pending = Completer<UiUxPlayerProgress>();
      final repository = _StudioRepository()..pendingSave = pending;
      await _open(tester, repository);
      await _findAllIssues(tester);
      final submit = tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Kirim Review'),
          )
          .onPressed!;

      submit();
      await tester.pumpAndSettle();
      submit();
      expect(repository.results, hasLength(1));
      expect(_retryButton(tester).onPressed, isNull);
      expect(_finishButton(tester).onPressed, isNull);

      pending.complete(_progress);
      await tester.pumpAndSettle();
      expect(_retryButton(tester).onPressed, isNotNull);
      expect(_finishButton(tester).onPressed, isNotNull);
      submit();
      await tester.pumpAndSettle();
      expect(repository.results, hasLength(1));

      await _tap(tester, find.text('Coba Lagi'));
      expect(find.text('0 dari 3 masalah ditemukan'), findsOneWidget);
      expect(repository.results.single['priority_order'], [
        'title-issue',
        'help-issue',
        'button-issue',
      ]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('stale retry and reorder callbacks cannot alter a pending save', (
    tester,
  ) async {
    final repository = _StudioRepository();
    await _open(tester, repository);
    await _findAllIssues(tester);
    final reorder = tester
        .widget<ReorderableListView>(find.byType(ReorderableListView))
        .onReorderItem!;
    await _tap(tester, find.text('Kirim Review'));
    final retry = _retryButton(tester).onPressed!;
    retry();
    await tester.pumpAndSettle();
    reorder(0, 2);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await _findAllIssues(tester);
    final pending = Completer<UiUxPlayerProgress>();
    repository.pendingSave = pending;
    await _tap(tester, find.text('Kirim Review'));
    retry();
    reorder(0, 2);
    await tester.pumpAndSettle();
    expect(find.text('Mission Selesai!'), findsOneWidget);
    expect(_retryButton(tester).onPressed, isNull);
    expect(repository.results, hasLength(2));

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    pending.complete(_progress);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'save failures unlock retry without mutating the submitted order',
    (tester) async {
      final repository = _StudioRepository()..failSave = true;
      await _open(tester, repository);
      await _findAllIssues(tester);
      await _tap(tester, find.text('Kirim Review'));

      expect(
        find.textContaining('Penyimpanan progres belum berhasil'),
        findsOneWidget,
      );
      expect(_retryButton(tester).onPressed, isNotNull);
      expect(_finishButton(tester).onPressed, isNotNull);
      await _tap(tester, find.text('Coba Lagi'));
      expect(repository.results.single['priority_order'], [
        'title-issue',
        'help-issue',
        'button-issue',
      ]);
      expect(find.text('0 dari 3 masalah ditemukan'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _open(
  WidgetTester tester,
  _StudioRepository repository, {
  bool android = false,
}) async {
  tester.view.physicalSize = const Size(1280, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        platform: android ? TargetPlatform.android : TargetPlatform.windows,
      ),
      home: UiUxStudioScreen(repository: repository),
    ),
  );
  await tester.pumpAndSettle();
  await _tap(tester, find.text('Review login siswa'));
  expect(find.textContaining('Cara bermain'), findsOneWidget);
  await _tap(tester, find.byKey(const ValueKey('arena-guide-start')));
  expect(find.textContaining('Audit desain'), findsOneWidget);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  final result = find.byKey(const ValueKey('arena-result-close'));
  if (result.evaluate().isNotEmpty &&
      !finder.evaluate().any(
        (element) => element.widget.key == result.evaluate().first.widget.key,
      )) {
    await tester.tap(result);
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _findAllIssues(WidgetTester tester) async {
  for (final text in ['Form siswa', 'Bantuan masuk', 'Masuk sekolah']) {
    final target = find
        .ancestor(of: find.text(text), matching: find.byType(GestureDetector))
        .first;
    await _tap(tester, target);
  }
  expect(find.text('3 dari 3 masalah ditemukan'), findsOneWidget);
  ScaffoldMessenger.of(
    tester.element(find.byType(ReorderableListView)),
  ).clearSnackBars();
  await tester.pumpAndSettle();
}

List<String> _order(WidgetTester tester) {
  final ids = ['title-issue', 'help-issue', 'button-issue'];
  ids.sort(
    (a, b) => tester
        .getTopLeft(find.byKey(ValueKey(a)))
        .dy
        .compareTo(tester.getTopLeft(find.byKey(ValueKey(b))).dy),
  );
  return ids;
}

OutlinedButton _retryButton(WidgetTester tester) => tester
    .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Coba Lagi'));

FilledButton _finishButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Selesai'));

final _mission = UiUxMission.fromMap({
  'id': 'review-mission',
  'title': 'Review login siswa',
  'description': 'Temukan masalah pada formulir masuk sekolah.',
  'objective': 'Periksa desain formulir masuk',
  'curriculum_order': 1,
  'xp_reward': 25,
  'game_type': 'visual_hotspot',
  'configuration': {
    'scenario': 'Siswa membutuhkan formulir masuk yang mudah dipahami.',
    'preview': {
      'title': 'Form siswa',
      'subtitle': '',
      'email_label': 'Email siswa',
      'password_label': 'Kata sandi',
      'primary_cta': 'Masuk sekolah',
      'helper_text': 'Bantuan masuk',
    },
    'issues': [
      {
        'id': 'title-issue',
        'target': 'title',
        'label': 'Judul membingungkan',
        'severity': 3,
      },
      {
        'id': 'help-issue',
        'target': 'helper_text',
        'label': 'Bantuan tidak jelas',
        'severity': 2,
      },
      {
        'id': 'button-issue',
        'target': 'primary_cta',
        'label': 'Tombol kurang jelas',
        'severity': 1,
      },
    ],
    'priority_order': ['title-issue', 'help-issue', 'button-issue'],
  },
});

final _progress = UiUxPlayerProgress.fromMap({
  'mission_id': _mission.id,
  'completed': true,
  'score': 100,
  'stars': 3,
  'xp_awarded': 25,
});

class _StudioRepository implements UiUxGameRepository {
  final results = <Map<String, dynamic>>[];
  Completer<UiUxPlayerProgress>? pendingSave;
  bool failSave = false;

  @override
  Future<List<UiUxMission>> getPublishedMissions() async => [_mission];

  @override
  Future<List<UiUxPlayerProgress>> getProgress() async => [];

  @override
  Future<UiUxPlayerProgress> submitProgress({
    required String missionId,
    required bool completed,
    required int score,
    required int stars,
    required int xpAwarded,
    required Map<String, dynamic> result,
  }) async {
    results.add(result);
    if (failSave) {
      throw StateError('Koneksi terputus');
    }
    return pendingSave?.future ?? _progress;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
