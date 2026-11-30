import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/data/uiux_game_repository.dart';
import 'package:si_learning/features/games/domain/uiux_game_models.dart';
import 'package:si_learning/features/games/presentation/screens/uiux_component_builder_screen.dart';

void main() {
  testWidgets(
    'email and password preview rows survive active tooltip and canvas edits',
    (tester) async {
      await _open(tester, _BuilderRepository());
      await _add(tester, 'Email siswa');
      expect(find.byKey(const ValueKey('email')), findsOneWidget);
      await _add(tester, 'Kata sandi');
      expect(find.byKey(const ValueKey('password')), findsOneWidget);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(_remove('email')));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Hapus'), findsOneWidget);
      await _add(tester, 'Masuk');
      expect(tester.takeException(), isNull);

      await tester.tap(_remove('password'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('password')), findsNothing);
      await _add(tester, 'Kata sandi');
      expect(find.byKey(const ValueKey('password')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'drag handles reorder preview rows in both directions with hovered tooltip',
    (tester) async {
      final repository = _BuilderRepository();
      await _open(tester, repository);
      await _add(tester, 'Email siswa');
      await _add(tester, 'Kata sandi');
      await _add(tester, 'Masuk');

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(_remove('password')));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Hapus'), findsOneWidget);
      await _dragRow(tester, 'email', 'button');
      expect(_rowOrder(tester), ['password', 'button', 'email']);
      expect(tester.takeException(), isNull);

      await _dragRow(tester, 'email', 'password');
      expect(_rowOrder(tester), ['email', 'password', 'button']);
      expect(tester.takeException(), isNull);

      await _tap(tester, find.text('Periksa Desain'));
      expect(repository.orders.single, ['email', 'password', 'button']);
    },
  );

  testWidgets(
    'canvas contents survive resizing across the desktop breakpoint',
    (tester) async {
      await _open(tester, _BuilderRepository());
      await _add(tester, 'Email siswa');
      await _add(tester, 'Kata sandi');

      for (final width in [899.0, 900.0, 360.0, 1280.0]) {
        tester.view.physicalSize = Size(width, 1800);
        await tester.pumpAndSettle();
        expect(_rowOrder(tester), ['email', 'password']);
        expect(tester.takeException(), isNull);
      }

      await _add(tester, 'Masuk');
      await tester.tap(_remove('email'));
      await tester.pumpAndSettle();
      expect(_rowOrder(tester), ['password', 'button']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('active remove tooltip survives reorder and sibling removal', (
    tester,
  ) async {
    await _open(tester, _BuilderRepository());
    await _addAll(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(_remove('password')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Hapus'), findsOneWidget);

    // A pointer-down dismisses tooltips. Preserve this overlay while the list
    // reparents rows, as happens when layout changes under the mouse pointer.
    tester
        .widget<ReorderableListView>(find.byType(ReorderableListView))
        .onReorderItem!(0, 2);
    await tester.pumpAndSettle();
    expect(_rowOrder(tester), ['password', 'button', 'email']);
    expect(tester.takeException(), isNull);

    await mouse.moveTo(tester.getCenter(_remove('email')));
    await tester.pump(const Duration(seconds: 1));
    tester.widget<IconButton>(_remove('password')).onPressed!();
    await tester.pumpAndSettle();
    expect(_rowOrder(tester), ['button', 'email']);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(1100, 1400);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('clearing canvas ignores an outstanding reorder callback', (
    tester,
  ) async {
    await _open(tester, _BuilderRepository());
    await _addAll(tester);
    final reorder = tester
        .widget<ReorderableListView>(find.byType(ReorderableListView))
        .onReorderItem!;
    await _tap(tester, find.text('Bersihkan'));
    reorder(0, 2);
    await tester.pumpAndSettle();
    expect(find.text('Canvas masih kosong'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long logo and checkbox labels fit a 360 pixel canvas', (
    tester,
  ) async {
    const logo = 'Sekolah teknologi dan pembelajaran sistem informasi';
    const checkbox = 'Saya setuju dengan ketentuan penggunaan aplikasi sekolah';
    final mission = UiUxMission.fromMap({
      ..._mission.toMap(),
      'id': _mission.id,
      'configuration': {
        ..._mission.configuration,
        'components': [
          {'id': 'logo', 'label': logo, 'type': 'logo'},
          {'id': 'checkbox', 'label': checkbox, 'type': 'checkbox'},
        ],
        'correct_order': ['logo', 'checkbox'],
      },
    });
    await _open(tester, _BuilderRepository(), mission: mission);
    tester.view.physicalSize = const Size(360, 1800);
    await tester.pumpAndSettle();
    await _add(tester, logo);
    await _add(tester, checkbox);
    expect(find.byKey(const ValueKey('logo')), findsOneWidget);
    expect(find.byKey(const ValueKey('checkbox')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pending save freezes result actions and waits for server XP', (
    tester,
  ) async {
    final pending = Completer<UiUxPlayerProgress>();
    final repository = _BuilderRepository()..pendingSave = pending;
    await _open(tester, repository);
    await _addAll(tester);
    await tester.tap(find.text('Periksa Desain'));
    await tester.pump();

    expect(repository.orders, [
      ['email', 'password', 'button'],
    ]);
    expect(find.text('Design Berhasil!'), findsOneWidget);
    expect(find.text('Menyimpan progres...'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('+25'), findsNothing);
    expect(_retryButton(tester).onPressed, isNull);
    expect(_finishButton(tester).onPressed, isNull);
    await tester.tap(find.text('Coba Lagi'));
    await tester.tap(find.text('Selesai'));
    await tester.pump();
    expect(repository.orders, hasLength(1));
    expect(find.text('Design Berhasil!'), findsOneWidget);

    pending.complete(_savedProgress(xp: 11));
    await tester.pumpAndSettle();
    expect(find.text('Progres tersimpan.'), findsOneWidget);
    expect(find.text('11'), findsOneWidget);
    expect(_retryButton(tester).onPressed, isNotNull);
    expect(_finishButton(tester).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed save preserves the order and retry saves it only once', (
    tester,
  ) async {
    final repository = _BuilderRepository()..failSave = true;
    await _open(tester, repository);
    await _addAll(tester);
    await _tap(tester, find.text('Periksa Desain'));
    expect(find.text('Design Berhasil!'), findsOneWidget);
    expect(
      find.textContaining('Menyimpan progres belum berhasil'),
      findsOneWidget,
    );
    expect(find.text('—'), findsOneWidget);
    expect(find.text('+25'), findsNothing);
    expect(_finishButton(tester).onPressed, isNull);
    expect(find.byType(ReorderableListView), findsNothing);

    final pending = Completer<UiUxPlayerProgress>();
    repository
      ..failSave = false
      ..pendingSave = pending;
    final resultDialog = find.byKey(const ValueKey('arena-result-close'));
    if (resultDialog.evaluate().isNotEmpty) {
      await tester.tap(resultDialog);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Simpan ulang'));
    await tester.pump();
    expect(repository.orders, [
      ['email', 'password', 'button'],
      ['email', 'password', 'button'],
    ]);
    expect(find.text('Simpan ulang'), findsNothing);
    expect(_retryButton(tester).onPressed, isNull);
    expect(_finishButton(tester).onPressed, isNull);
    pending.complete(_savedProgress(xp: 11));
    await tester.pumpAndSettle();
    expect(find.text('Progres tersimpan.'), findsOneWidget);
    expect(find.text('11'), findsOneWidget);
    expect(find.text('100/100'), findsOneWidget);
    expect(repository.orders, hasLength(2));

    await _tap(tester, find.text('Coba Lagi'));
    expect(find.text('Canvas masih kosong'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('finishing save after leaving the screen does not set state', (
    tester,
  ) async {
    final pending = Completer<UiUxPlayerProgress>();
    await _open(tester, _BuilderRepository()..pendingSave = pending);
    await _addAll(tester);
    await tester.tap(find.text('Periksa Desain'));
    await tester.pump();
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    pending.complete(_savedProgress());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final configuration in <Map<String, dynamic>>[
    {
      'components': 'invalid list',
      'correct_order': ['email'],
    },
    {
      'components': [
        {'id': 'email', 'label': 'Email siswa', 'type': 'email'},
        {'id': 'email', 'label': 'Email lain', 'type': 'email'},
      ],
      'correct_order': ['email'],
    },
    {
      'components': [
        {'id': 'email', 'label': 'Email siswa', 'type': 'email'},
      ],
      'correct_order': ['unknown'],
    },
    {
      'components': [
        {'id': 'email', 'label': 'Email siswa', 'type': 'email'},
      ],
      'correct_order': ['email', 'email'],
    },
    {
      'components': [
        {'id': 'email', 'label': 'Email siswa', 'type': 'email'},
      ],
      'correct_order': 'email',
    },
  ]) {
    testWidgets(
      'invalid builder configuration shows recoverable feedback $configuration',
      (tester) async {
        final repository = _BuilderRepository();
        final mission = UiUxMission.fromMap({
          ..._mission.toMap(),
          'id': _mission.id,
          'configuration': configuration,
        });
        await _open(tester, repository, mission: mission);
        expect(
          find.textContaining('Misi belum dapat dimainkan.'),
          findsOneWidget,
        );
        expect(find.text('Periksa Desain'), findsNothing);
        expect(find.byType(ReorderableListView), findsNothing);
        expect(repository.orders, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }
}

Future<void> _open(
  WidgetTester tester,
  _BuilderRepository repository, {
  UiUxMission? mission,
}) async {
  tester.view.physicalSize = const Size(1280, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(platform: TargetPlatform.windows),
      home: UiUxComponentBuilderScreen(
        mission: mission ?? _mission,
        repository: repository,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _addAll(WidgetTester tester) async {
  await _add(tester, 'Email siswa');
  await _add(tester, 'Kata sandi');
  await _add(tester, 'Masuk');
}

OutlinedButton _retryButton(WidgetTester tester) => tester
    .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Coba Lagi'));

FilledButton _finishButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Selesai'));

UiUxPlayerProgress _savedProgress({int xp = 25}) => UiUxPlayerProgress.fromMap({
  'mission_id': _mission.id,
  'completed': true,
  'score': 100,
  'stars': 3,
  'xp_awarded': xp,
});

Future<void> _add(WidgetTester tester, String label) =>
    _tap(tester, find.widgetWithText(InkWell, label));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  final result = find.byKey(const ValueKey('arena-result-close'));
  if (result.evaluate().isNotEmpty) {
    await tester.tap(result);
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _remove(String id) => find.descendant(
  of: find.byKey(ValueKey(id)),
  matching: find.byType(IconButton),
);

List<String> _rowOrder(WidgetTester tester) {
  final ids = [
    'email',
    'password',
    'button',
  ].where((id) => find.byKey(ValueKey(id)).evaluate().isNotEmpty).toList();
  ids.sort(
    (a, b) => tester
        .getTopLeft(find.byKey(ValueKey(a)))
        .dy
        .compareTo(tester.getTopLeft(find.byKey(ValueKey(b))).dy),
  );
  return ids;
}

Future<void> _dragRow(WidgetTester tester, String from, String to) async {
  final row = find.byKey(ValueKey(from));
  final handle = find
      .descendant(of: row, matching: find.byType(ReorderableDragStartListener))
      .first;
  await tester.ensureVisible(handle);
  await tester.pumpAndSettle();
  final start = tester.getCenter(handle);
  final destination = tester.getRect(find.byKey(ValueKey(to)));
  final direction = destination.center.dy > start.dy ? 1 : -1;
  final endY = direction > 0 ? destination.bottom + 70 : destination.top - 70;
  final gesture = await tester.startGesture(start);
  await tester.pump();
  await gesture.moveBy(Offset(0, direction * 12));
  await tester.pump(const Duration(milliseconds: 100));
  for (var step = 1; step <= 6; step++) {
    await gesture.moveTo(
      Offset(start.dx, start.dy + (endY - start.dy) * step / 6),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(milliseconds: 500));
  await gesture.up();
  await tester.pumpAndSettle();
}

final _mission = UiUxMission.fromMap({
  'id': 'builder-mission',
  'title': 'Formulir masuk',
  'description': 'Susun formulir masuk sekolah.',
  'objective': 'Susun formulir masuk',
  'xp_reward': 25,
  'game_type': 'component_builder',
  'configuration': {
    'instruction': 'Tempatkan email, kata sandi, dan tombol masuk.',
    'screen_title': 'Masuk sekolah',
    'components': [
      {'id': 'email', 'label': 'Email siswa', 'type': 'email'},
      {'id': 'password', 'label': 'Kata sandi', 'type': 'password'},
      {'id': 'button', 'label': 'Masuk', 'type': 'button'},
    ],
    'correct_order': ['email', 'password', 'button'],
  },
});

class _BuilderRepository implements UiUxGameRepository {
  final orders = <List<String>>[];
  Completer<UiUxPlayerProgress>? pendingSave;
  bool failSave = false;

  @override
  Future<List<UiUxPlayerProgress>> getProgress() async => const [];

  @override
  Future<UiUxPlayerProgress> submitProgress({
    required String missionId,
    required bool completed,
    required int score,
    required int stars,
    required int xpAwarded,
    required Map<String, dynamic> result,
  }) async {
    orders.add(List<String>.from(result['component_order'] as List));
    if (failSave) throw StateError('Koneksi terputus.');
    if (pendingSave != null) return pendingSave!.future;
    return UiUxPlayerProgress.fromMap({
      'mission_id': missionId,
      'completed': completed,
      'score': score,
      'stars': stars,
      'xp_awarded': xpAwarded,
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
