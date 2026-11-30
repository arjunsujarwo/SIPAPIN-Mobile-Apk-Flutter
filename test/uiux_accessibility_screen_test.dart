import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/data/uiux_game_repository.dart';
import 'package:si_learning/features/games/domain/uiux_game_models.dart';
import 'package:si_learning/features/games/presentation/screens/uiux_accessibility_admin_screen.dart';
import 'package:si_learning/features/games/presentation/screens/uiux_accessibility_screen.dart';

void main() {
  for (final configuration in <Map<String, dynamic>>[
    {'tasks': 'invalid'},
    _configuration({'current_value': 'invalid'}),
    _configuration({'min_value': 7, 'max_value': 1}),
    _configuration({'current_value': double.nan}),
    _configuration({'target_value': 8}),
  ]) {
    testWidgets(
      'invalid mission shows an error instead of building a slider $configuration',
      (tester) async {
        final repository = _Repository();
        await _open(tester, repository, configuration: configuration);

        expect(
          find.textContaining('Konfigurasi mission tidak valid.'),
          findsOneWidget,
        );
        expect(find.byType(Slider), findsNothing);
        expect(find.text('Final Audit'), findsNothing);
        expect(repository.results, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'valid mission evaluates controls and keeps submitted values after retry',
    (tester) async {
      final repository = _Repository();
      await _open(tester, repository);

      expect(
        find.textContaining('Konfigurasi mission tidak valid.'),
        findsNothing,
      );
      tester.widget<Slider>(find.byType(Slider)).onChanged!(7);
      await tester.pump();
      await _tap(tester, 'Berikutnya');
      tester.widget<Switch>(find.byType(Switch)).onChanged!(true);
      await tester.pump();
      await _tap(tester, 'Final Audit');

      expect(find.text('Accessibility Audit Passed!'), findsOneWidget);
      expect(repository.results.single['slider_values'], {'contrast': 7});
      expect(repository.results.single['toggle_values'], {'labels': true});
      await _tap(tester, 'Coba Lagi');

      expect(tester.widget<Slider>(find.byType(Slider)).value, 2.1);
      await _tap(tester, 'Berikutnya');
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(repository.results.single['slider_values'], {'contrast': 7});
      expect(repository.results.single['toggle_values'], {'labels': true});
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('retry and finish stay disabled while saving progress', (
    tester,
  ) async {
    final repository = _Repository()
      ..pendingSave = Completer<UiUxPlayerProgress>();
    await _open(tester, repository);
    await _tap(tester, 'Final Audit');
    expect(find.text('+25'), findsNothing);

    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Coba Lagi'),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Selesai'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Coba Lagi'));
    await tester.pump();
    expect(find.text('Audit Belum Lulus'), findsOneWidget);
    expect(repository.results, hasLength(1));

    repository.pendingSave!.complete(_progress());
    await tester.pumpAndSettle();
    expect(find.text('+25'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Coba Lagi'),
          )
          .onPressed,
      isNotNull,
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Selesai'))
          .onPressed,
      isNotNull,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'offline progress can be saved again without restarting the mission',
    (tester) async {
      final repository = _Repository()
        ..saveError = const SocketException('private host');
      await _open(tester, repository);
      await _tap(tester, 'Final Audit');
      expect(find.byKey(const ValueKey('progress-save-error')), findsOneWidget);
      expect(find.textContaining('Periksa internet'), findsWidgets);
      expect(find.textContaining('private host'), findsNothing);
      repository.saveError = null;
      await tester.ensureVisible(
        find.byKey(const ValueKey('retry-progress-save')),
      );
      await tester.tap(find.byKey(const ValueKey('retry-progress-save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('progress-save-error')), findsNothing);
      expect(repository.results, hasLength(2));
      expect(repository.results.first, repository.results.last);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'malformed stored mission stays visible in admin with friendly edit error',
    (tester) async {
      final repository = _Repository()
        ..missions = [
          _mission({'tasks': 'invalid'}),
        ];
      await _open(tester, repository, admin: true);

      expect(find.text('Audit aksesibilitas'), findsOneWidget);
      expect(find.textContaining('Tasks harus berupa daftar.'), findsOneWidget);
      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Tasks harus berupa daftar.'),
        findsNWidgets(2),
      );
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _open(
  WidgetTester tester,
  _Repository repository, {
  Map<String, dynamic>? configuration,
  bool admin = false,
}) async {
  tester.view.physicalSize = const Size(1280, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: admin
          ? UiUxAccessibilityAdminScreen(repository: repository)
          : UiUxAccessibilityScreen(
              mission: _mission(configuration ?? _configuration()),
              repository: repository,
            ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
  final result = find.byKey(const ValueKey('arena-result-close'));
  if (result.evaluate().isNotEmpty) {
    await tester.tap(result);
    await tester.pumpAndSettle();
  }
}

UiUxMission _mission(Map<String, dynamic> configuration) =>
    UiUxMission.fromMap({
      'id': 'audit-mission',
      'title': 'Audit aksesibilitas',
      'description': 'Perbaiki masalah aksesibilitas.',
      'objective': 'Perbaiki formulir masuk',
      'game_type': 'accessibility_audit',
      'curriculum_order': 11,
      'xp_reward': 25,
      'configuration': configuration,
    });

Map<String, dynamic> _configuration([Map<String, dynamic> slider = const {}]) =>
    {
      'instruction': 'Tingkatkan kontras dan aktifkan label.',
      'screen_title': 'Form masuk',
      'tasks': [
        {
          'id': 'contrast',
          'title': 'Kontras teks',
          'type': 'slider',
          'current_value': 2.1,
          'target_value': 4.5,
          'min_value': 1,
          'max_value': 7,
          'unit': ':1',
          ...slider,
        },
        {
          'id': 'labels',
          'title': 'Label input',
          'type': 'toggle',
          'enabled': false,
          'expected_enabled': true,
        },
      ],
    };

UiUxPlayerProgress _progress() => UiUxPlayerProgress.fromMap({
  'mission_id': 'audit-mission',
  'completed': true,
  'score': 100,
  'stars': 3,
  'xp_awarded': 25,
});

class _Repository implements UiUxGameRepository {
  final results = <Map<String, dynamic>>[];
  List<UiUxMission> missions = [];
  Completer<UiUxPlayerProgress>? pendingSave;
  Object? saveError;

  @override
  Future<List<UiUxMission>> getAdminMissions() async => missions;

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
    if (saveError != null) throw saveError!;
    return pendingSave?.future ?? _progress();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
