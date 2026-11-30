import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/domain/programming_program.dart';
import 'package:si_learning/features/games/presentation/widgets/programming_workspace.dart';

void main() {
  Future<_WorkspaceHarnessState> open(
    WidgetTester tester, {
    List<ProgrammingBlock> initial = const [],
    int maxBlocks = 100,
    int maxDepth = 6,
    Size size = const Size(1000, 1800),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final key = GlobalKey<_WorkspaceHarnessState>();
    await tester.pumpWidget(
      MaterialApp(
        home: _WorkspaceHarness(
          key: key,
          initial: initial,
          maxBlocks: maxBlocks,
          maxDepth: maxDepth,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return key.currentState!;
  }

  testWidgets('tap placement constructs nested loops and generated source', (
    tester,
  ) async {
    final harness = await open(tester);
    await _tapPalette(tester, 'repeat');
    await _tapContainer(tester, '1.body');
    await _tapPalette(tester, 'forward');
    await _tapPalette(tester, 'right');
    await _tapContainer(tester, 'root');
    await _tapPalette(tester, 'hello');

    expect(harness.program.map((block) => block.type), ['repeat', 'hello']);
    expect(harness.program.first.body.map((block) => block.type), [
      'forward',
      'right',
    ]);
    expect(harness.program.first.count, 2);
    expect(
      ProgrammingCodeGenerator.generate(harness.program, 'python'),
      contains('for '),
    );
    expect(find.text('4/100 blok'), findsOneWidget);

    final repeatId = harness.program.first.id!;
    final rightId = harness.program.first.body.last.id!;
    await _tapBlockAction(tester, repeatId, 'Tambah pengulangan');
    expect(harness.program.first.count, 3);
    await _tapBlockAction(tester, rightId, 'Naikkan blok');
    expect(harness.program.first.body.first.type, 'right');
    await _tapBlockAction(tester, rightId, 'Hapus blok');
    expect(harness.program.first.body.single.type, 'forward');
  });

  testWidgets('drag palette and existing blocks between nested containers', (
    tester,
  ) async {
    final harness = await open(tester);
    await _dragTo(
      tester,
      find.byKey(const ValueKey('palette-forward')),
      _containerHeader('root'),
    );
    expect(harness.program.single.type, 'forward');
    await _tapPalette(tester, 'repeat');
    final forwardId = harness.program.first.id;
    final source = find.descendant(
      of: find.byKey(ValueKey('block-$forwardId')),
      matching: find.byIcon(Icons.drag_indicator_rounded),
    );
    await _dragTo(tester, source, _containerHeader('2.body'));
    expect(harness.program.single.type, 'repeat');
    expect(harness.program.single.body.single.type, 'forward');
    expect(harness.program.single.body.single.id, forwardId);
  });

  testWidgets('if else tap placement edits independent branch conditions', (
    tester,
  ) async {
    final harness = await open(tester);
    await _tapPalette(tester, 'if_else');
    await _tapContainer(tester, '1.body');
    await _tapPalette(tester, 'forward');
    await _tapContainer(tester, '1.else');
    await _tapPalette(tester, 'right');
    final condition = find.byKey(
      ValueKey('condition-${harness.program.first.id}'),
    );
    await tester.ensureVisible(condition);
    await tester.pumpAndSettle();
    await tester.tap(condition);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jalan kiri bebas').last);
    await tester.pumpAndSettle();
    expect(harness.program.single.condition, 'path_left');
    expect(harness.program.single.body.single.type, 'forward');
    expect(harness.program.single.elseBody.single.type, 'right');
  });

  testWidgets('block budget and nesting depth keep authored program intact', (
    tester,
  ) async {
    final harness = await open(tester, maxBlocks: 2, maxDepth: 1);
    await _tapPalette(tester, 'repeat');
    await _tapContainer(tester, '1.body');
    await _tapPalette(tester, 'forward');
    expect(harness.program.single.body, isEmpty);
    expect(find.text('Blok bersarang maksimal 1 tingkat.'), findsOneWidget);
    await _tapContainer(tester, 'root');
    await _tapPalette(tester, 'forward');
    await _tapPalette(tester, 'right');
    expect(harness.program.length, 2);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Maksimal 2 blok untuk misi ini.'), findsOneWidget);
  });

  testWidgets('deep nested workspace scrolls on a narrow mobile screen', (
    tester,
  ) async {
    await open(
      tester,
      size: const Size(320, 800),
      initial: [
        ProgrammingBlock(
          type: 'while',
          id: 'outer',
          body: [
            ProgrammingBlock(
              type: 'repeat',
              id: 'middle',
              body: [
                ProgrammingBlock(
                  type: 'if_else',
                  id: 'inner',
                  body: [ProgrammingBlock(type: 'forward', id: 'move')],
                  elseBody: [ProgrammingBlock(type: 'right', id: 'turn')],
                ),
              ],
            ),
          ],
        ),
      ],
    );
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const ValueKey('block-turn')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

Future<void> _tapPalette(WidgetTester tester, String type) async {
  final finder = find.byKey(ValueKey('palette-$type'));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _containerHeader(String path) => find
    .descendant(
      of: find.byKey(ValueKey('workspace-$path')),
      matching: find.byType(InkWell),
    )
    .first;

Future<void> _tapContainer(WidgetTester tester, String path) async {
  final finder = _containerHeader(path);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _tapBlockAction(
  WidgetTester tester,
  String id,
  String tooltip,
) async {
  final finder = find
      .descendant(
        of: find.byKey(ValueKey('block-$id')),
        matching: find.byTooltip(tooltip),
      )
      .first;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _dragTo(WidgetTester tester, Finder source, Finder target) async {
  await tester.ensureVisible(source);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  final gesture = await tester.startGesture(tester.getCenter(source));
  await gesture.moveBy(const Offset(0, 12));
  await tester.pump();
  await gesture.moveTo(tester.getCenter(target));
  await tester.pump(const Duration(milliseconds: 200));
  await gesture.up();
  await tester.pumpAndSettle();
}

class _WorkspaceHarness extends StatefulWidget {
  const _WorkspaceHarness({
    required this.initial,
    required this.maxBlocks,
    required this.maxDepth,
    super.key,
  });
  final List<ProgrammingBlock> initial;
  final int maxBlocks, maxDepth;

  @override
  State<_WorkspaceHarness> createState() => _WorkspaceHarnessState();
}

class _WorkspaceHarnessState extends State<_WorkspaceHarness> {
  late List<ProgrammingBlock> program = List.of(widget.initial);

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SingleChildScrollView(
      child: ProgrammingWorkspace(
        program: program,
        allowedBlocks: ProgrammingBlock.types.toList(),
        maxBlocks: widget.maxBlocks,
        maxNestingDepth: widget.maxDepth,
        onChanged: (next) => setState(() => program = next),
      ),
    ),
  );
}
