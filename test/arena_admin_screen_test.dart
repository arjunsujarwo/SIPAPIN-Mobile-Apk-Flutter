import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/domain/programming_program.dart';
import 'package:si_learning/features/games/presentation/screens/arena_repository.dart';
import 'package:si_learning/features/games/presentation/screens/programming_mission_admin_screen.dart';

void main() {
  testWidgets('loads persisted programming missions and publication totals', (
    tester,
  ) async {
    final repo = _FakeArenaRepository();
    await _open(tester, repo);

    expect(repo.adminRequested, isTrue);
    expect(find.text('Langkah pertama'), findsOneWidget);
    expect(find.text('Belok kanan'), findsOneWidget);
    expect(find.text('2 Mission'), findsOneWidget);
    expect(find.text('1 Published'), findsOneWidget);
    expect(find.text('1 Draft'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed mission loading can be retried', (tester) async {
    final repo = _FakeArenaRepository()..failLoad = true;
    await _open(tester, repo);
    expect(find.text('Gagal memuat mission'), findsOneWidget);
    repo.failLoad = false;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(repo.loadCalls, 2);
    expect(find.text('Langkah pertama'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('refresh reloads the persisted mission list', (tester) async {
    final repo = _FakeArenaRepository();
    await _open(tester, repo);
    repo.customMission = _mission(
      'one',
      1,
      'Mission dari server terbaru',
      true,
    );
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(repo.loadCalls, 2);
    expect(find.text('Mission dari server terbaru'), findsOneWidget);
    expect(find.text('Langkah pertama'), findsNothing);
  });

  testWidgets('empty missions offer a working creation action', (tester) async {
    final repo = _FakeArenaRepository()..empty = true;
    await _open(tester, repo);
    expect(find.text('Belum ada mission'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Tambah Mission'));
    await tester.pumpAndSettle();

    expect(find.text('Buat Programming Mission'), findsOneWidget);
    expect(_field('Judul Mission'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('creates a draft mission with the entered metadata', (
    tester,
  ) async {
    final repo = _FakeArenaRepository();
    await _open(tester, repo);
    await tester.tap(
      find.widgetWithText(FloatingActionButton, 'Tambah Mission'),
    );
    await tester.pumpAndSettle();
    await _enter(tester, 'Judul Mission', 'Mission percobaan');
    await _enter(tester, 'Deskripsi', 'Antar robot menuju bendera.');
    await _enter(tester, 'Level', '3');
    await _enter(tester, 'Hadiah XP', '45');
    await _save(tester, creating: true);

    expect(repo.created, isTrue);
    expect(repo.saved!.id, isEmpty);
    expect(repo.saved!.title, 'Mission percobaan');
    expect(repo.saved!.description, 'Antar robot menuju bendera.');
    expect(repo.saved!.level, 3);
    expect(repo.saved!.xp, 45);
    expect(repo.saved!.published, isFalse);
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('Mission percobaan'), findsOneWidget);
    expect(repo.loadCalls, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing updates the existing mission while preserving its ID', (
    tester,
  ) async {
    final repo = _FakeArenaRepository();
    await _open(tester, repo);
    await _edit(tester);
    await _enter(tester, 'Judul Mission', 'Langkah pertama diperbarui');
    await _enter(tester, 'Deskripsi', 'Ikuti jalur menuju bendera biru.');
    await _enter(tester, 'Hadiah XP', '35');
    await _save(tester);

    expect(repo.created, isFalse);
    expect(repo.saved!.id, 'one');
    expect(repo.saved!.title, 'Langkah pertama diperbarui');
    expect(repo.saved!.description, 'Ikuti jalur menuju bendera biru.');
    expect(repo.saved!.xp, 35);
    expect(repo.saved!.startX, 0);
    expect(repo.saved!.startY, 2);
    expect(repo.saved!.goalY, 1);
    expect(find.text('Langkah pertama diperbarui'), findsOneWidget);
  });

  testWidgets('publication can be changed through the mission editor', (
    tester,
  ) async {
    final repo = _FakeArenaRepository();
    await _open(tester, repo);
    await _edit(tester, index: 1);
    final publication = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(SwitchListTile),
    );
    await _reveal(tester, publication);
    await tester.tap(publication);
    await _save(tester);

    expect(repo.saved!.id, 'two');
    expect(repo.saved!.published, isTrue);
    expect(repo.saved!.title, 'Belok kanan');
    expect(repo.saved!.allowedBlocks, ['forward', 'left', 'right', 'hello']);
    expect(find.text('2 Published'), findsOneWidget);
    expect(find.text('0 Draft'), findsOneWidget);
  });

  testWidgets(
    'failed saving reports the error and allows reopening for retry',
    (tester) async {
      final repo = _FakeArenaRepository()
        ..failSave = true
        ..customMission = _advancedMission.copyWith(
          id: 'one',
          title: 'Langkah pertama',
        );
      await _open(tester, repo);
      await _edit(tester);
      await _enter(tester, 'Judul Mission', 'Perubahan setelah koneksi pulih');
      await _enter(tester, 'Tinggi papan', '5');
      await _reveal(tester, find.text('Pengaturan Lanjutan'));
      await tester.tap(find.text('Pengaturan Lanjutan'));
      await tester.pumpAndSettle();
      await _enter(tester, 'Maksimal Blok', '8');
      await _save(tester);

      expect(
        find.textContaining('Menyimpan misi belum berhasil'),
        findsOneWidget,
      );
      expect(repo.saved, isNull);
      expect(repo.saveAttempts.single.title, 'Perubahan setelah koneksi pulih');
      expect(find.text('Langkah pertama'), findsOneWidget);
      repo.failSave = false;
      await tester.tap(find.widgetWithText(SnackBarAction, 'Coba lagi'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(_field('Judul Mission')).controller!.text,
        'Perubahan setelah koneksi pulih',
      );
      expect(
        tester.widget<TextField>(_field('Tinggi papan')).controller!.text,
        '5',
      );
      await _reveal(tester, find.text('Pengaturan Lanjutan'));
      await tester.tap(find.text('Pengaturan Lanjutan'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(_field('Maksimal Blok')).controller!.text,
        '8',
      );
      await _save(tester);
      expect(repo.saved!.title, 'Perubahan setelah koneksi pulih');
      expect(repo.saved!.toMap(), repo.saveAttempts.first.toMap());
      expect(repo.saveAttempts, hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('failed creation retains its draft and creation mode on retry', (
    tester,
  ) async {
    final repo = _FakeArenaRepository()..failSave = true;
    await _open(tester, repo);
    await tester.tap(
      find.widgetWithText(FloatingActionButton, 'Tambah Mission'),
    );
    await tester.pumpAndSettle();
    await _enter(tester, 'Judul Mission', 'Mission baru setelah koneksi pulih');
    await _enter(tester, 'Deskripsi', 'Antar robot menuju bendera.');
    await _enter(tester, 'Tinggi papan', '4');
    await _save(tester, creating: true);
    expect(repo.saved, isNull);
    expect(repo.saveAttempts, hasLength(1));

    repo.failSave = false;
    await tester.tap(find.widgetWithText(SnackBarAction, 'Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Buat Programming Mission'), findsOneWidget);
    expect(
      tester.widget<TextField>(_field('Judul Mission')).controller!.text,
      'Mission baru setelah koneksi pulih',
    );
    await _save(tester, creating: true);

    expect(repo.created, isTrue);
    expect(repo.saved!.id, isEmpty);
    expect(repo.saved!.boardHeight, 4);
    expect(repo.saved!.toMap(), repo.saveAttempts.first.toMap());
    expect(repo.saveAttempts, hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('deletion can be canceled without changing repository data', (
    tester,
  ) async {
    final repo = _FakeArenaRepository();
    await _open(tester, repo);
    await _requestDelete(tester);
    expect(find.text('Hapus mission?'), findsOneWidget);
    expect(find.textContaining('Progress mahasiswa'), findsOneWidget);
    expect(repo.deleteCalls, 0);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    expect(repo.deleteCalls, 0);
    expect(find.text('Langkah pertama'), findsOneWidget);
  });

  testWidgets('confirmed deletion removes the chosen mission and refreshes', (
    tester,
  ) async {
    final repo = _FakeArenaRepository();
    await _open(tester, repo);
    await _requestDelete(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await tester.pumpAndSettle();

    expect(repo.deleted, 'one');
    expect(repo.deleteCalls, 1);
    expect(repo.loadCalls, 2);
    expect(find.text('Langkah pertama'), findsNothing);
    expect(find.text('Belok kanan'), findsOneWidget);
    expect(find.text('Mission berhasil dihapus.'), findsOneWidget);
  });

  testWidgets('failed deletion keeps the persisted mission visible', (
    tester,
  ) async {
    final repo = _FakeArenaRepository()..failDelete = true;
    await _open(tester, repo);
    await _requestDelete(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await tester.pumpAndSettle();

    expect(repo.deleted, isNull);
    expect(find.text('Langkah pertama'), findsOneWidget);
    expect(
      find.textContaining('Menghapus misi belum berhasil'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('blank required fields and invalid titles are not persisted', (
    tester,
  ) async {
    final repo = _FakeArenaRepository();
    await _open(tester, repo);
    await tester.tap(
      find.widgetWithText(FloatingActionButton, 'Tambah Mission'),
    );
    await tester.pumpAndSettle();
    await _save(tester, creating: true);
    expect(find.text('Field ini wajib diisi.'), findsWidgets);
    expect(repo.saveAttempts, isEmpty);

    await _enter(tester, 'Judul Mission', 'ab');
    await _enter(tester, 'Deskripsi', 'Antar robot ke tujuan.');
    await _save(tester, creating: true);
    expect(find.textContaining('Judul misi harus berisi'), findsOneWidget);
    expect(repo.saveAttempts, isEmpty);
    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('coordinates outside the board are rejected before saving', (
    tester,
  ) async {
    final repo = _FakeArenaRepository();
    await _open(tester, repo);
    await _edit(tester);
    final goalX = _field('X').at(1);
    await _reveal(tester, goalX);
    await tester.enterText(goalX, '3');
    await _save(tester);

    expect(find.text('Posisi tujuan berada di luar papan.'), findsOneWidget);
    expect(repo.saveAttempts, isEmpty);
    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets(
    'editing preserves a rectangular board and advanced configuration',
    (tester) async {
      final repo = _FakeArenaRepository()..customMission = _advancedMission;
      await _open(tester, repo);
      await _edit(tester);
      await _enter(tester, 'Judul Mission', 'Labirin bersyarat diperbarui');
      await _save(tester);

      final saved = repo.saved!;
      expect(saved.id, _advancedMission.id);
      expect(saved.size, 5);
      expect(saved.boardHeight, 4);
      expect(saved.obstacles, _advancedMission.obstacles);
      expect(saved.collectibles, _advancedMission.collectibles);
      expect(saved.allowedBlocks, _advancedMission.allowedBlocks);
      expect(saved.requiredBlocks, _advancedMission.requiredBlocks);
      expect(saved.maxBlocks, 5);
      expect(saved.maxInstructions, 90);
      expect(saved.maxLoopIterations, 30);
      expect(saved.maxNestingDepth, 4);
      expect(saved.stepDelayMs, 180);
      expect(saved.curriculumOrder, 5);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'shrinking board height rejects an existing start outside the board',
    (tester) async {
      final repo = _FakeArenaRepository()..customMission = _advancedMission;
      await _open(tester, repo);
      await _edit(tester);
      await _enter(tester, 'Tinggi papan', '3');
      await _save(tester);

      expect(
        find.text('Posisi awal karakter berada di luar papan.'),
        findsOneWidget,
      );
      expect(repo.saveAttempts, isEmpty);
    },
  );

  testWidgets('advanced limits and required blocks are saved together', (
    tester,
  ) async {
    final repo = _FakeArenaRepository();
    await _open(tester, repo);
    await _edit(tester);
    final repeat = find.widgetWithText(FilterChip, 'Ulangi');
    await _reveal(tester, repeat);
    await tester.tap(repeat);
    await _reveal(tester, find.text('Pengaturan Lanjutan'));
    await tester.tap(find.text('Pengaturan Lanjutan'));
    await tester.pumpAndSettle();
    await _enter(tester, 'Maksimal Blok', '8');
    await _enter(tester, 'Maks. Instruksi', '120');
    await _enter(tester, 'Batas Loop', '20');
    await _enter(tester, 'Kedalaman Logika', '3');
    await _enter(tester, 'Delay Animasi', '180');
    await _enter(tester, 'Urutan Kurikulum', '7');
    final requiredRepeat = find.widgetWithText(FilterChip, 'Ulangi').last;
    await _reveal(tester, requiredRepeat);
    await tester.tap(requiredRepeat);
    await _save(tester);

    expect(repo.saved!.allowedBlocks, contains('repeat'));
    expect(repo.saved!.requiredBlocks, ['repeat']);
    expect(repo.saved!.maxBlocks, 8);
    expect(repo.saved!.maxInstructions, 120);
    expect(repo.saved!.maxLoopIterations, 20);
    expect(repo.saved!.maxNestingDepth, 3);
    expect(repo.saved!.stepDelayMs, 180);
    expect(repo.saved!.curriculumOrder, 7);
  });

  testWidgets('invalid advanced limits are rejected before repository writes', (
    tester,
  ) async {
    final repo = _FakeArenaRepository();
    await _open(tester, repo);
    await _edit(tester);
    await _reveal(tester, find.text('Pengaturan Lanjutan'));
    await tester.tap(find.text('Pengaturan Lanjutan'));
    await tester.pumpAndSettle();
    await _enter(tester, 'Maksimal Blok', '0');
    await _save(tester);

    expect(
      find.text('Maksimal blok harus antara 1 sampai 100.'),
      findsOneWidget,
    );
    expect(repo.saveAttempts, isEmpty);
  });

  testWidgets(
    'saving a collapsed empty advanced field restores its inline error and draft',
    (tester) async {
      final repo = _FakeArenaRepository();
      await _open(tester, repo);
      await _edit(tester);
      await _enter(tester, 'Judul Mission', 'Mission dengan batas baru');
      final advanced = find.text('Pengaturan Lanjutan');
      await _reveal(tester, advanced);
      await tester.tap(advanced);
      await tester.pumpAndSettle();
      await _enter(tester, 'Maksimal Blok', '');
      await _reveal(tester, advanced);
      await tester.tap(advanced);
      await tester.pumpAndSettle();
      expect(_field('Maksimal Blok'), findsNothing);

      await _save(tester);

      expect(repo.saveAttempts, isEmpty);
      expect(find.byType(Dialog), findsOneWidget);
      expect(_field('Maksimal Blok'), findsOneWidget);
      expect(find.text('Field ini wajib diisi.'), findsOneWidget);
      expect(
        tester.widget<TextField>(_field('Judul Mission')).controller!.text,
        'Mission dengan batas baru',
      );
      expect(tester.takeException(), isNull);

      await _enter(tester, 'Maksimal Blok', '8');
      await _save(tester);
      expect(repo.saved!.maxBlocks, 8);
      expect(repo.saved!.title, 'Mission dengan batas baru');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'board painting saves obstacles and collectibles without overlap',
    (tester) async {
      final repo = _FakeArenaRepository();
      await _open(tester, repo);
      await _edit(tester);
      final obstacleMode = _boardMode('Edit Penghalang');
      await _reveal(tester, obstacleMode);
      await tester.tap(obstacleMode);
      await tester.pumpAndSettle();
      final obstacle = _cell(1, 1, width: 3);
      await _reveal(tester, obstacle);
      await tester.tap(obstacle);
      await tester.pumpAndSettle();

      final collectibleMode = _boardMode('Edit Collectible');
      await _reveal(tester, collectibleMode);
      await tester.tap(collectibleMode);
      await tester.pumpAndSettle();
      await _reveal(tester, _cell(2, 1, width: 3));
      await tester.tap(_cell(2, 1, width: 3));
      await tester.pumpAndSettle();
      await _save(tester);

      expect(repo.saved!.obstacles, const [GridPoint(x: 1, y: 1)]);
      expect(repo.saved!.collectibles, const [GridPoint(x: 2, y: 1)]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('obstacles cannot cover the character start or goal', (
    tester,
  ) async {
    final repo = _FakeArenaRepository();
    await _open(tester, repo);
    await _edit(tester);
    await _reveal(tester, _boardMode('Edit Penghalang'));
    await tester.tap(_boardMode('Edit Penghalang'));
    await tester.pumpAndSettle();
    await _reveal(tester, _cell(0, 2, width: 3));
    await tester.tap(_cell(0, 2, width: 3));
    await tester.pumpAndSettle();
    expect(
      find.text('Posisi awal karakter tidak dapat dijadikan penghalang.'),
      findsOneWidget,
    );
    await _reveal(tester, _cell(0, 1, width: 3));
    await tester.tap(_cell(0, 1, width: 3));
    await tester.pumpAndSettle();
    expect(
      find.text('Posisi tujuan tidak dapat dijadikan penghalang.'),
      findsOneWidget,
    );
    await _save(tester);
    expect(repo.saved!.obstacles, isEmpty);
  });

  testWidgets('mission list and editor support 320 pixels with enlarged text', (
    tester,
  ) async {
    final repo = _FakeArenaRepository();
    await _open(tester, repo, size: const Size(320, 800), textScale: 1.3);
    expect(tester.takeException(), isNull);
    await _edit(tester);
    expect(tester.takeException(), isNull);
    await _enter(tester, 'Judul Mission', 'Mission layar kecil');
    await _save(tester);

    expect(repo.saved!.title, 'Mission layar kecil');
    expect(tester.takeException(), isNull);
  });
}

Future<void> _open(
  WidgetTester tester,
  _FakeArenaRepository repository, {
  Size size = const Size(1200, 2000),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: ProgrammingMissionAdminScreen(repository: repository),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _edit(WidgetTester tester, {int index = 0}) async {
  final action = find.text('Edit Mission').at(index);
  await _reveal(tester, action);
  await tester.tap(action);
  await tester.pumpAndSettle();
}

Future<void> _requestDelete(WidgetTester tester) async {
  final action = find.byTooltip('Hapus mission').first;
  await _reveal(tester, action);
  await tester.tap(action);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String label, String value) async {
  final field = _field(label);
  await _reveal(tester, field);
  await tester.enterText(field, value);
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester, {bool creating = false}) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  final action = find.text(creating ? 'Buat Mission' : 'Simpan Perubahan');
  await _reveal(tester, action);
  await tester.tap(action);
  await tester.pumpAndSettle();
}

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

Finder _boardMode(String title) => find.descendant(
  of: find.ancestor(of: find.text(title), matching: find.byType(Row)).first,
  matching: find.byType(Switch),
);

Finder _cell(int x, int y, {required int width}) => find
    .descendant(
      of: find
          .descendant(of: find.byType(Dialog), matching: find.byType(GridView))
          .first,
      matching: find.byType(InkWell),
    )
    .at(y * width + x);

class _FakeArenaRepository implements ArenaRepository {
  ArenaMission? customMission;
  bool adminRequested = false;
  bool failLoad = false;
  bool failSave = false;
  bool failDelete = false;
  bool empty = false;
  bool created = false;
  int loadCalls = 0;
  int deleteCalls = 0;
  ArenaMission? saved;
  String? deleted;
  final saveAttempts = <ArenaMission>[];
  final _updated = <String, ArenaMission>{};
  final _created = <ArenaMission>[];
  final _deletedIds = <String>{};

  @override
  Future<List<ArenaMission>> missions({bool admin = false}) async {
    loadCalls++;
    adminRequested = admin;
    if (failLoad) throw StateError('Offline');
    if (empty) return [];
    return [
          customMission ?? _mission('one', 1, 'Langkah pertama', true),
          _mission('two', 2, 'Belok kanan', false),
          ..._created,
        ]
        .where((mission) => !_deletedIds.contains(mission.id))
        .map((mission) => _updated[mission.id] ?? mission)
        .toList();
  }

  @override
  Future<void> saveMission(
    ArenaMission mission, {
    bool creating = false,
  }) async {
    saveAttempts.add(mission);
    if (failSave) throw StateError('Offline');
    saved = mission;
    created = creating;
    if (creating) {
      _created.add(mission.copyWith(id: 'created-${_created.length + 1}'));
    } else {
      _updated[mission.id] = mission;
    }
  }

  @override
  Future<void> deleteMission(String id) async {
    deleteCalls++;
    if (failDelete) throw StateError('Offline');
    deleted = id;
    _deletedIds.add(id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ArenaMission _mission(String id, int level, String title, bool published) =>
    ArenaMission(
      id: id,
      title: title,
      description: 'Antar robot menuju bendera.',
      level: level,
      size: 3,
      startX: 0,
      startY: 2,
      direction: 0,
      goalX: 0,
      goalY: 1,
      allowedBlocks: const ['forward', 'left', 'right', 'hello'],
      xp: 20,
      published: published,
    );

const _advancedMission = ArenaMission(
  id: 'advanced',
  title: 'Labirin bersyarat',
  description: 'Ikuti koridor dan ambil kristal di tujuan.',
  level: 1,
  size: 5,
  boardHeight: 4,
  startX: 0,
  startY: 3,
  direction: 0,
  goalX: 4,
  goalY: 0,
  obstacles: [GridPoint(x: 1, y: 1)],
  collectibles: [GridPoint(x: 4, y: 0)],
  allowedBlocks: ['forward', 'left', 'right', 'while', 'if_else'],
  requiredBlocks: ['while', 'if_else'],
  maxBlocks: 5,
  maxInstructions: 90,
  maxLoopIterations: 30,
  maxNestingDepth: 4,
  stepDelayMs: 180,
  curriculumOrder: 5,
  xp: 80,
  published: true,
);
