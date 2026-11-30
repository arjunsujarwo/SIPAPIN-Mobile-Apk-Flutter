import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/data/uiux_game_repository.dart';
import 'package:si_learning/features/games/domain/uiux_game_models.dart';
import 'package:si_learning/features/games/presentation/screens/uiux_component_builder_admin_screen.dart';
import 'package:si_learning/features/games/presentation/screens/uiux_mission_admin_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets('category navigation and mission list fit a small screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(home: UiUxMissionAdminScreen(repository: _FakeRepository())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Design Builder'), findsOneWidget);
    expect(find.text('Level 6?10'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'connection failure offers retry and loads missions after recovery',
    (tester) async {
      final repository = _FakeRepository()
        ..loadError = const SocketException('private host');
      await tester.pumpWidget(
        MaterialApp(
          home: UiUxComponentBuilderAdminScreen(repository: repository),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Periksa internet'), findsOneWidget);
      expect(find.textContaining('private host'), findsNothing);
      repository.loadError = null;
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(find.text('Belum ada mission Component Builder.'), findsOneWidget);
    },
  );

  testWidgets('database failures do not claim the internet is down', (
    tester,
  ) async {
    final repository = _FakeRepository()
      ..loadError = const PostgrestException(
        message: 'private SQL',
        code: '42P01',
      );
    await tester.pumpWidget(
      MaterialApp(
        home: UiUxComponentBuilderAdminScreen(repository: repository),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('layanan data mengalami kendala'),
      findsOneWidget,
    );
    expect(find.textContaining('Periksa internet'), findsNothing);
    expect(find.textContaining('private SQL'), findsNothing);
    expect(find.text('Coba lagi'), findsOneWidget);
  });

  testWidgets('new mission order lookup errors show feedback', (tester) async {
    final repository = _FakeRepository()
      ..orderError = const SocketException('private host');
    await tester.pumpWidget(
      MaterialApp(
        home: UiUxComponentBuilderAdminScreen(repository: repository),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tambah misi'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Periksa internet'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('database order lookup errors show feedback', (tester) async {
    final repository = _FakeRepository()
      ..orderError = const PostgrestException(message: 'Database offline');
    await tester.pumpWidget(
      MaterialApp(
        home: UiUxComponentBuilderAdminScreen(repository: repository),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tambah misi'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('layanan data mengalami kendala'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('malformed stored configuration does not crash admin editing', (
    tester,
  ) async {
    final repository = _FakeRepository()
      ..missions = [
        UiUxMission.fromMap({
          'id': 'invalid-mission',
          'title': 'Mission tidak valid',
          'game_type': 'component_builder',
          'curriculum_order': 6,
          'configuration': {'components': 'invalid'},
        }),
      ];
    await tester.pumpWidget(
      MaterialApp(
        home: UiUxComponentBuilderAdminScreen(repository: repository),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mission tidak valid'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Data yang diterima tidak sesuai'),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving during order lookup does not open a stale dialog', (
    tester,
  ) async {
    final order = Completer<int>();
    final repository = _FakeRepository()..pendingOrder = order;
    await tester.pumpWidget(
      MaterialApp(
        home: UiUxComponentBuilderAdminScreen(repository: repository),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tambah misi'));
    await tester.pump();
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    order.complete(6);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _FakeRepository implements UiUxGameRepository {
  List<UiUxMission> missions = [];
  Object? orderError;
  Object? loadError;
  Completer<int>? pendingOrder;

  @override
  Future<List<UiUxMission>> getAdminMissions() async {
    if (loadError != null) throw loadError!;
    return missions;
  }

  @override
  Future<int> nextCurriculumOrder() async {
    if (orderError != null) {
      throw orderError!;
    }
    return pendingOrder?.future ?? 6;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
