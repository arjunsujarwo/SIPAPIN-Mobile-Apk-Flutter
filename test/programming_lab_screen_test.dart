import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/dashboard/presentation/screens/student_games_screen.dart';
import 'package:si_learning/features/games/domain/programming_engine.dart';
import 'package:si_learning/features/games/domain/programming_program.dart';
import 'package:si_learning/features/games/presentation/screens/arena_repository.dart';
import 'package:si_learning/features/games/presentation/screens/programming_lab_screen.dart';
import 'package:si_learning/features/games/presentation/widgets/programming_workspace.dart';

void main() {
  Future<void> open(
    WidgetTester tester,
    _FakeArenaRepository repository,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.windows),
        home: ProgrammingLabScreen(repository: repository),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('dashboard opens standalone missions without course providers', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _FakeArenaRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StudentGamesScreen(
            onBrowseCourses: () {},
            arenaRepository: repository,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Programming Lab'));
    await tester.pumpAndSettle();
    expect(find.text('Cara bermain'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('arena-guide-start')));
    await tester.pumpAndSettle();
    expect(find.byType(ProgrammingLabScreen), findsOneWidget);
    expect(find.text('Total XP: 0'), findsOneWidget);
    expect(find.text('Level 1: Langkah pertama · 25 XP'), findsOneWidget);
    await _tap(tester, 'Maju');
    await _tap(tester, 'Jalankan');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('arena-result-close')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('arena-result-details')));
    await tester.pumpAndSettle();
    expect(find.text('Kode program (PYTHON)'), findsOneWidget);
    expect(repository.submissions, 1);
  });

  testWidgets(
    'mission palette respects admin restrictions and saved character',
    (tester) async {
      final repository = _FakeArenaRepository()..selectedCharacter = 'fox';
      await open(tester, repository);
      Finder palette(String label) => find.descendant(
        of: find.byType(ProgrammingWorkspace),
        matching: find.text(label),
      );
      expect(palette('Maju'), findsOneWidget);
      expect(palette('Belok kanan'), findsNothing);
      expect(palette('Belok kiri'), findsNothing);
      expect(palette('Katakan Halo'), findsNothing);
      expect(_characterLabel('Rubah'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Jalankan'))
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets(
    'completed missions persist and repeating does not duplicate XP',
    (tester) async {
      final repository = _FakeArenaRepository();
      await open(tester, repository);
      await _tap(tester, 'Maju');
      await _tap(tester, 'Jalankan');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(repository.submissions, 1);
      expect(find.text('Total XP: 25'), findsOneWidget);
      expect(find.text('1 dari 1 misi selesai'), findsOneWidget);
      expect(find.text('Misi selesai · +25 XP'), findsOneWidget);

      await _tap(tester, 'Jalankan');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(repository.submissions, 2);
      expect(find.text('Total XP: 25'), findsOneWidget);
      expect(find.text('Misi selesai.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(home: ProgrammingLabScreen(repository: repository)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Total XP: 25'), findsOneWidget);
      expect(find.text('1 dari 1 misi selesai'), findsOneWidget);
    },
  );

  testWidgets('single step and pause preserve position until program resumes', (
    tester,
  ) async {
    final repository = _FakeArenaRepository()
      ..missionList = [_mission(goalY: 0)];
    await open(tester, repository);
    await _tap(tester, 'Maju');
    await _tap(tester, 'Maju');
    await _tap(tester, 'Satu langkah');
    expect(find.text('1 dari 2 blok dijalankan'), findsOneWidget);
    expect(repository.submissions, 0);
    await _tap(tester, 'Lanjutkan');
    await tester.pump(const Duration(milliseconds: 80));
    await _tap(tester, 'Jeda');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('1 dari 2 blok dijalankan'), findsOneWidget);
    expect(repository.submissions, 0);
    await _tap(tester, 'Lanjutkan');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(repository.submissions, 1);
    expect(find.text('2 dari 2 blok dijalankan'), findsOneWidget);
  });

  testWidgets('crossing the finish before hitting an edge is not a win', (
    tester,
  ) async {
    final repository = _FakeArenaRepository();
    await open(tester, repository);
    for (var i = 0; i < 3; i++) {
      await _tap(tester, 'Maju');
    }
    await _tap(tester, 'Jalankan');
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.pumpAndSettle();
    expect(repository.submissions, 0);
    expect(
      find.textContaining('Karakter keluar dari batas papan.'),
      findsWidgets,
    );
    expect(find.text('3 dari 3 blok dijalankan'), findsOneWidget);
    expect(find.text('Total XP: 0'), findsOneWidget);
  });

  testWidgets(
    'a failed result save can retry without running the program again',
    (tester) async {
      final repository = _FakeArenaRepository()..failSubmit = true;
      await open(tester, repository);
      await _tap(tester, 'Maju');
      await _tap(tester, 'Jalankan');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Menyimpan progres belum berhasil'),
        findsOneWidget,
      );
      expect(find.text('Total XP: 0'), findsOneWidget);
      repository.failSubmit = false;
      await _tap(tester, 'Simpan hasil');
      await tester.pumpAndSettle();
      expect(repository.submissions, 2);
      expect(find.text('Total XP: 25'), findsOneWidget);
      expect(find.text('1 dari 1 blok dijalankan'), findsOneWidget);
      expect(find.text('Simpan hasil'), findsNothing);
    },
  );

  testWidgets('server rejection replaces the local completion feedback', (
    tester,
  ) async {
    const feedback = 'Aturan misi telah berubah. Muat ulang misi.';
    final repository = _FakeArenaRepository()
      ..submissionResult = {'correct': false, 'error': feedback};
    await open(tester, repository);
    await _tap(tester, 'Maju');
    await _tap(tester, 'Jalankan');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(repository.submissions, 1);
    expect(find.text(feedback), findsOneWidget);
    expect(find.text('Menyimpan progres...'), findsNothing);
    expect(find.text('Misi selesai'), findsNothing);
    expect(find.text('Simpan hasil'), findsNothing);
    expect(find.text('Total XP: 0'), findsOneWidget);
    expect(find.text('0 dari 1 misi selesai'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('loading can retry and empty missions can refresh', (
    tester,
  ) async {
    final repository = _FakeArenaRepository()..failLoad = true;
    await open(tester, repository);
    expect(
      find.text(
        'Memuat arena belum berhasil. Coba lagi; jika masalah berlanjut, hubungi admin.',
      ),
      findsOneWidget,
    );
    repository.failLoad = false;
    repository.missionList = [];
    await _tap(tester, 'Coba lagi');
    await tester.pumpAndSettle();
    expect(
      find.text('Belum ada misi yang dipublikasikan admin.'),
      findsOneWidget,
    );
    repository.missionList = [_mission()];
    await _tap(tester, 'Periksa misi baru');
    await tester.pumpAndSettle();
    expect(find.text('Total XP: 0'), findsOneWidget);
  });

  testWidgets(
    'first unfinished mission is selected and next mission clears the program',
    (tester) async {
      final repository = _FakeArenaRepository()
        ..missionList = [
          _mission(),
          _mission(id: 'mission-2', level: 2),
          _mission(id: 'mission-3', level: 3),
        ]
        ..savedProgress = [_progress()];
      await open(tester, repository);
      expect(
        tester
            .widget<ChoiceChip>(
              find.widgetWithText(
                ChoiceChip,
                'Level 2: Langkah pertama · 25 XP',
              ),
            )
            .selected,
        isTrue,
      );
      await _tap(tester, 'Maju');
      await _tap(tester, 'Satu langkah');
      await tester.pumpAndSettle();
      await _tap(tester, 'Misi berikutnya');
      expect(
        tester
            .widget<ChoiceChip>(
              find.widgetWithText(
                ChoiceChip,
                'Level 3: Langkah pertama · 25 XP',
              ),
            )
            .selected,
        isTrue,
      );
      expect(find.text('0/100 blok'), findsOneWidget);
    },
  );

  testWidgets('XP keeps the saved award when an admin edits a reward', (
    tester,
  ) async {
    final repository = _FakeArenaRepository()
      ..missionList = [_mission(xp: 100)]
      ..savedProgress = [_progress()];
    await open(tester, repository);
    expect(find.text('Total XP: 25'), findsOneWidget);
    expect(find.text('Level 1: Langkah pertama · 100 XP'), findsOneWidget);
  });

  testWidgets(
    'curriculum missions precede legacy levels without mutating source',
    (tester) async {
      final repository = _FakeArenaRepository()
        ..missionList = [
          _mission(id: 'legacy', level: 1),
          _mission(id: 'curriculum-5', level: 13, curriculumOrder: 5),
          _mission(id: 'curriculum-1', level: 9, curriculumOrder: 1),
        ]
        ..savedProgress = [_progress(missionId: 'curriculum-1')];
      await open(tester, repository);
      final missionChips = tester
          .widgetList<ChoiceChip>(find.byType(ChoiceChip))
          .where((chip) {
            final text = (chip.label as Text).data ?? '';
            return text.startsWith('Misi ') || text.startsWith('Level ');
          })
          .toList();
      expect(missionChips.map((chip) => (chip.label as Text).data), [
        'Misi 1: Langkah pertama · 25 XP',
        'Misi 5: Langkah pertama · 25 XP',
        'Level 1: Langkah pertama · 25 XP',
      ]);
      expect(missionChips[1].selected, isTrue);
      expect(repository.missionList.map((mission) => mission.id), [
        'legacy',
        'curriculum-5',
        'curriculum-1',
      ]);
    },
  );

  testWidgets(
    'legacy completion keeps XP without inventing a block record until replay',
    (tester) async {
      final legacy = ArenaPlayerProgress.fromMap({
        'user_id': 'student-1',
        'mission_id': 'mission-1',
        'completed_at': DateTime.utc(2026, 10, 25).toIso8601String(),
        'best_block_count': null,
        'xp_awarded': 25,
      });
      expect(legacy.bestBlockCount, 0);
      final repository = _FakeArenaRepository()..savedProgress = [legacy];
      await open(tester, repository);
      expect(find.text('Total XP: 25'), findsOneWidget);
      expect(find.text('1 dari 1 misi selesai'), findsOneWidget);
      expect(find.textContaining('Rekor tersingkatmu:'), findsNothing);

      await _tap(tester, 'Maju');
      await _tap(tester, 'Jalankan');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Total XP: 25'), findsOneWidget);
      expect(find.text('Rekor tersingkatmu: 1 blok'), findsOneWidget);
      expect(repository.submissions, 1);
    },
  );

  testWidgets(
    'program changes reset execution and code matches the chosen language',
    (tester) async {
      final repository = _FakeArenaRepository()
        ..missionList = [_mission(goalY: 0)];
      await open(tester, repository);
      await _tap(tester, 'Maju');
      await _tap(tester, 'Maju');
      await _tap(tester, 'Satu langkah');
      expect(find.text('1 dari 2 blok dijalankan'), findsOneWidget);
      await tester.tap(find.byTooltip('Hapus blok').at(1));
      await tester.pump();
      expect(find.text('0 dari 1 blok dijalankan'), findsOneWidget);
      await _tap(tester, 'Dart');
      expect(find.textContaining('robot.moveForward();'), findsOneWidget);
      await _tap(tester, 'PHP');
      expect(find.textContaining(r'$robot->moveForward();'), findsOneWidget);
      expect(repository.submissions, 0);
    },
  );

  testWidgets(
    'character save failure preserves the previous choice and can retry',
    (tester) async {
      final repository = _FakeArenaRepository()..failCharacter = true;
      await open(tester, repository);
      await _tap(tester, 'Rubah');
      expect(_characterLabel('Robot'), findsOneWidget);
      expect(
        find.text('Karakter gagal disimpan. Silakan pilih kembali.'),
        findsOneWidget,
      );
      repository.failCharacter = false;
      await _tap(tester, 'Rubah');
      expect(_characterLabel('Rubah'), findsOneWidget);
      expect(repository.selectedCharacter, 'fox');
    },
  );

  testWidgets('closing an arena during loading or animation is safe', (
    tester,
  ) async {
    final repository = _FakeArenaRepository();
    final pending = Completer<List<ArenaMission>>();
    repository.pendingMissions = pending;
    await tester.pumpWidget(
      MaterialApp(home: ProgrammingLabScreen(repository: repository)),
    );
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    pending.complete([_mission()]);
    await tester.pump();
    expect(tester.takeException(), isNull);
    repository.pendingMissions = null;
    await open(tester, repository);
    await _tap(tester, 'Maju');
    await _tap(tester, 'Jalankan');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(repository.submissions, 0);
  });

  testWidgets('arena fits a narrow mobile screen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: ProgrammingLabScreen(repository: _FakeArenaRepository()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Blok perintah'),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('550px window shows Programming Lab with actions at bottom', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(550, 1020);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.windows),
        home: ProgrammingLabScreen(repository: _FakeArenaRepository()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Programming Lab'), findsOneWidget);
    expect(find.text('Arena'), findsOneWidget);
    expect(find.byType(ProgrammingWorkspace), findsOneWidget);
    final runButton = find.byKey(const ValueKey('programming-run'));
    expect(tester.getBottomRight(runButton).dy, greaterThan(900));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'nested repeat submits its AST and stop preserves the workspace',
    (tester) async {
      final repository = _AdvancedArenaRepository()
        ..missionList = [
          ArenaMission(
            id: 'repeat-mission',
            title: 'Latihan pengulangan',
            description: 'Ulangi maju dua kali.',
            level: 1,
            size: 3,
            startX: 0,
            startY: 2,
            direction: 0,
            goalX: 0,
            goalY: 0,
            allowedBlocks: const ['forward', 'repeat'],
            requiredBlocks: const ['repeat'],
            maxBlocks: 2,
            xp: 25,
            published: true,
          ),
        ];
      await open(tester, repository);
      await _tap(tester, 'Ulangi');
      await _selectWorkspace(tester, '1.body');
      await _tap(tester, 'Maju');
      await _tap(tester, 'Satu langkah');
      await _tap(tester, 'Hentikan');
      expect(find.text('2/2 blok'), findsOneWidget);
      expect(find.text('0 dari 1 blok dijalankan'), findsOneWidget);
      expect(repository.submittedProgram, isNull);
      await _tap(tester, 'Jalankan');
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
      await tester.pumpAndSettle();
      expect(repository.submittedProgram!.single.type, 'repeat');
      expect(repository.submittedProgram!.single.body.single.type, 'forward');
      expect(find.text('Total XP: 25'), findsOneWidget);
      expect(find.text('Muat program tersimpan'), findsOneWidget);
    },
  );

  testWidgets(
    'fifth mission plays nested while and if else from the workspace',
    (tester) async {
      final repository = _AdvancedArenaRepository()
        ..missionList = [
          ArenaMission(
            id: 'corridor-mission',
            title: 'Robot cerdas di koridor',
            description: 'Ikuti koridor dan ambil permata di bendera.',
            level: 13,
            curriculumOrder: 5,
            size: 5,
            startX: 0,
            startY: 4,
            direction: 0,
            goalX: 4,
            goalY: 0,
            allowedBlocks: const ['forward', 'right', 'while', 'if_else'],
            requiredBlocks: const ['while', 'if_else'],
            obstacles: [
              for (var x = 1; x < 5; x++)
                for (var y = 1; y < 5; y++) GridPoint(x: x, y: y),
            ],
            collectibles: const [GridPoint(x: 4, y: 0)],
            maxBlocks: 5,
            xp: 25,
            published: true,
          ),
        ];
      await open(tester, repository);
      expect(
        find.text('Misi 5: Robot cerdas di koridor · 25 XP'),
        findsOneWidget,
      );
      await _tap(tester, 'Selama');
      final whileCondition = find.byKey(
        const ValueKey('condition-workspace-0'),
      );
      await tester.ensureVisible(whileCondition);
      await tester.tap(whileCondition);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Masih ada permata').last);
      await tester.pumpAndSettle();

      await _selectWorkspace(tester, '1.body');
      await _tap(tester, 'Jika / jika tidak');
      await _selectWorkspace(tester, '1.body.1.body');
      await _tap(tester, 'Maju');
      await _selectWorkspace(tester, '1.body.1.else');
      await _tap(tester, 'Belok kanan');
      expect(find.text('4/5 blok'), findsOneWidget);
      await _tap(tester, 'Jalankan');
      // Nine loop bodies (four north, one turn, four east), then the false
      // condition: 10 while checks + 9 if checks + 9 primitive instructions.
      for (var i = 0; i < 28; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
      await tester.pumpAndSettle();
      expect(find.text('Permata: 1/1 dikumpulkan'), findsOneWidget);
      expect(find.textContaining('Kolom 5, baris 1'), findsOneWidget);
      expect(repository.submissions, 1);
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      expect(find.text('Total XP: 25'), findsOneWidget);
      expect(find.text('Misi selesai · +25 XP'), findsOneWidget);
      final loop = repository.submittedProgram!.single;
      expect(loop.type, 'while');
      expect(loop.condition, 'items_remaining');
      final branch = loop.body.single;
      expect(branch.type, 'if_else');
      expect(branch.condition, 'path_ahead');
      expect(branch.body.single.type, 'forward');
      expect(branch.elseBody.single.type, 'right');

      await _tap(tester, 'Bersihkan');
      expect(find.text('0/5 blok'), findsOneWidget);
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      await _tap(tester, 'Muat program tersimpan');
      expect(find.text('4/5 blok'), findsOneWidget);
      await _tap(tester, 'Python');
      await tester.scrollUntilVisible(
        find.textContaining('while robot.items_remaining():'),
        500,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.textContaining('while robot.items_remaining():'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('admin preview plays a real mission without Supabase session', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.windows),
        home: ProgrammingLabScreen(previewMission: _mission()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pratinjau Programming Lab'), findsOneWidget);
    await _tap(tester, 'Maju');
    await _tap(tester, 'Jalankan');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(
      find.text('Pratinjau berhasil. Progres siswa tidak diubah.'),
      findsOneWidget,
    );
    expect(find.text('Total XP: 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _tap(WidgetTester tester, String text) async {
  final result = find.byKey(const ValueKey('arena-result-close'));
  if (result.evaluate().isNotEmpty) {
    await tester.tap(result);
    await tester.pumpAndSettle();
  }
  if (const ['Robot', 'Rubah', 'Burung Hantu', 'Kucing'].contains(text)) {
    await tester.ensureVisible(find.byTooltip('Pilih karakter'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Pilih karakter'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PopupMenuItem<String>, text));
    await tester.pumpAndSettle();
    return;
  }
  final target = text == 'Bersihkan'
      ? find.byTooltip('Bersihkan program')
      : find.text(text).first;
  await tester.ensureVisible(target);
  if (text == 'Jeda' || text == 'Hentikan') {
    await tester.pump();
  } else {
    await tester.pumpAndSettle();
  }
  await tester.tap(target);
  await tester.pump();
}

Future<void> _selectWorkspace(WidgetTester tester, String path) async {
  final target = find
      .descendant(
        of: find.byKey(ValueKey('workspace-$path')),
        matching: find.byType(InkWell),
      )
      .first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Finder _characterLabel(String label) => find.descendant(
  of: find.byTooltip('Pilih karakter'),
  matching: find.text(label),
);

ArenaMission _mission({
  String id = 'mission-1',
  int level = 1,
  int goalY = 1,
  int xp = 25,
  int? curriculumOrder,
}) => ArenaMission(
  id: id,
  title: 'Langkah pertama',
  description: 'Bawa karakter ke bendera.',
  level: level,
  curriculumOrder: curriculumOrder,
  size: 3,
  startX: 0,
  startY: 2,
  direction: 0,
  goalX: 0,
  goalY: goalY,
  allowedBlocks: const ['forward'],
  xp: xp,
  published: true,
);

ArenaPlayerProgress _progress({String missionId = 'mission-1'}) =>
    ArenaPlayerProgress(
      userId: 'student-1',
      missionId: missionId,
      completedAt: DateTime.utc(2026, 10, 25),
      bestBlockCount: 1,
      xpAwarded: 25,
    );

class _FakeArenaRepository implements ArenaRepository {
  List<ArenaMission> missionList = [_mission()];
  List<ArenaPlayerProgress> savedProgress = [];
  String selectedCharacter = 'robot';
  bool failLoad = false, failSubmit = false, failCharacter = false;
  Map<String, dynamic>? submissionResult;
  int submissions = 0;
  Completer<List<ArenaMission>>? pendingMissions;

  @override
  Future<List<ArenaMission>> missions({bool admin = false}) async {
    if (pendingMissions != null) return pendingMissions!.future;
    if (failLoad) throw StateError('Network unavailable');
    return missionList;
  }

  @override
  Future<List<ArenaPlayerProgress>> progress() async => List.of(savedProgress);

  @override
  Future<String> character() async => selectedCharacter;

  @override
  Future<void> selectCharacter(String id) async {
    if (failCharacter) throw StateError('Network unavailable');
    selectedCharacter = id;
  }

  @override
  Future<Map<String, dynamic>> submitProgram(
    String missionId,
    List<ProgrammingBlock> program,
  ) => submit(missionId, program.map((block) => block.type).toList());

  @override
  Future<Map<String, dynamic>> submit(
    String missionId,
    List<String> blocks,
  ) async {
    submissions++;
    if (failSubmit) throw StateError('Network unavailable');
    if (submissionResult != null) return submissionResult!;
    final first = !savedProgress.any((row) => row.missionId == missionId);
    if (first) savedProgress.add(_progress(missionId: missionId));
    return {
      'correct': true,
      'first_completion': first,
      'xp_awarded': first ? 25 : 0,
      'total_xp': savedProgress.fold<int>(
        0,
        (total, row) => total + row.xpAwarded,
      ),
      'best_block_count': blocks.length,
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AdvancedArenaRepository extends _FakeArenaRepository {
  List<ProgrammingBlock>? submittedProgram;

  @override
  Future<Map<String, dynamic>> submitProgram(
    String missionId,
    List<ProgrammingBlock> program,
  ) async {
    submittedProgram = List.of(program);
    submissions++;
    if (failSubmit) throw StateError('Network unavailable');
    final mission = missionList.singleWhere((row) => row.id == missionId);
    final evaluation = ProgrammingEngine.run(
      board: mission.board,
      program: program,
    );
    if (!evaluation.reachedGoal) {
      return {'correct': false, 'error': evaluation.error};
    }
    final index = savedProgress.indexWhere((row) => row.missionId == missionId);
    final first = index < 0;
    final blockCount = program.fold<int>(
      0,
      (total, block) => total + block.blockCount,
    );
    final previous = first ? null : savedProgress[index];
    if (previous == null ||
        previous.bestBlockCount <= 0 ||
        blockCount <= previous.bestBlockCount) {
      final progress = ArenaPlayerProgress(
        userId: 'student-1',
        missionId: missionId,
        completedAt: previous?.completedAt ?? DateTime.utc(2026, 10, 25),
        bestBlockCount: blockCount,
        xpAwarded: previous?.xpAwarded ?? mission.xp,
        solutionProgram: program,
      );
      if (first) {
        savedProgress.add(progress);
      } else {
        savedProgress[index] = progress;
      }
    }
    return {
      'correct': true,
      'first_completion': first,
      'xp_awarded': first ? mission.xp : 0,
      'total_xp': savedProgress.fold<int>(
        0,
        (total, row) => total + row.xpAwarded,
      ),
      'best_block_count': savedProgress
          .singleWhere((row) => row.missionId == missionId)
          .bestBlockCount,
    };
  }
}
