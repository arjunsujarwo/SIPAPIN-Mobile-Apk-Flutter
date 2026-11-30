import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/domain/programming_engine.dart';
import 'package:si_learning/features/games/domain/programming_program.dart';

ProgrammingBoard board({
  int width = 5,
  int height = 5,
  int startX = 0,
  int startY = 4,
  int direction = 0,
  int goalX = 0,
  int goalY = 1,
  List<GridPoint> obstacles = const [],
  List<GridPoint> collectibles = const [],
  List<String> allowedBlocks = const [
    'forward',
    'left',
    'right',
    'hello',
    'repeat',
    'if',
    'if_else',
    'while',
  ],
  List<String> requiredBlocks = const [],
  int maxBlocks = 100,
  int maxInstructions = 1000,
  int maxLoopIterations = 100,
  int maxNestingDepth = 6,
}) => ProgrammingBoard(
  width: width,
  height: height,
  startX: startX,
  startY: startY,
  direction: direction,
  goalX: goalX,
  goalY: goalY,
  obstacles: obstacles,
  collectibles: collectibles,
  allowedBlocks: allowedBlocks,
  requiredBlocks: requiredBlocks,
  maxBlocks: maxBlocks,
  maxInstructions: maxInstructions,
  maxLoopIterations: maxLoopIterations,
  maxNestingDepth: maxNestingDepth,
);

ProgrammingBlock block(
  String type, {
  String? id,
  int count = 2,
  String condition = 'path_ahead',
  List<ProgrammingBlock> body = const [],
  List<ProgrammingBlock> elseBody = const [],
}) => ProgrammingBlock(
  type: type,
  id: id,
  count: count,
  condition: condition,
  body: body,
  elseBody: elseBody,
);

List<ProgrammingBlock> moves(List<String> commands) =>
    commands.map((command) => block(command)).toList();

ProgrammingRunResult run(
  List<ProgrammingBlock> program, {
  ProgrammingBoard? mission,
}) => ProgrammingEngine.run(board: mission ?? board(), program: program);

void main() {
  group('ProgrammingBlock serialization', () {
    test('round trips nested branches and stable workspace IDs', () {
      final source = block(
        'repeat',
        id: 'root',
        count: 3,
        body: [
          block(
            'if_else',
            id: 'sensor',
            condition: 'path_left',
            body: [block('left', id: 'turn')],
            elseBody: [block('forward', id: 'walk')],
          ),
        ],
      );
      final restored = ProgrammingBlock.fromJson(source.toJson());

      expect(restored.toJson(), source.toJson());
      expect(restored.blockCount, 4);
      expect(
        restored
            .copyWith(count: 5)
            .body
            .map((child) => child.toJson())
            .toList(),
        source.body.map((child) => child.toJson()).toList(),
      );
      expect(() => restored.body.add(block('hello')), throwsUnsupportedError);
    });

    test('upgrades primitive legacy programs and rejects malformed JSON', () {
      expect(ProgrammingBlock.fromJson('forward').type, 'forward');
      expect(
        () => ProgrammingBlock.fromJson({'type': 'repeat', 'body': 4}),
        throwsFormatException,
      );
      expect(
        () => ProgrammingBlock.fromJson({'type': 'repeat', 'count': 2.5}),
        throwsFormatException,
      );
      expect(
        () => ProgrammingBlock.fromJson({'type': 3}),
        throwsFormatException,
      );
    });
  });

  group('ProgrammingBoard validation', () {
    test(
      'round trips rectangular boards, limits, obstacles, and goal pickup',
      () {
        final source = board(
          width: 6,
          height: 5,
          goalX: 4,
          goalY: 0,
          obstacles: [const GridPoint(x: 1, y: 3)],
          collectibles: [const GridPoint(x: 4, y: 0)],
          requiredBlocks: ['while'],
          maxBlocks: 7,
        );
        final restored = ProgrammingBoard.fromConfig(source.toConfig());

        expect(restored.configurationError, isNull);
        expect(restored.toConfig(), source.toConfig());
        expect(restored.collectibles.single, const GridPoint(x: 4, y: 0));
      },
    );

    test(
      'rejects obstacle overlaps, duplicate items, invalid limits and blocks',
      () {
        expect(
          board(obstacles: [const GridPoint(x: 0, y: 4)]).configurationError,
          isNotNull,
        );
        expect(
          board(obstacles: [const GridPoint(x: 0, y: 1)]).configurationError,
          isNotNull,
        );
        expect(
          board(
            obstacles: [const GridPoint(x: 2, y: 2)],
            collectibles: [const GridPoint(x: 2, y: 2)],
          ).configurationError,
          isNotNull,
        );
        expect(
          board(
            collectibles: [
              const GridPoint(x: 2, y: 2),
              const GridPoint(x: 2, y: 2),
            ],
          ).configurationError,
          isNotNull,
        );
        expect(board(maxInstructions: 2001).configurationError, isNotNull);
        expect(
          board(allowedBlocks: ['forward', 'teleport']).configurationError,
          isNotNull,
        );
        expect(
          board(
            allowedBlocks: ['forward'],
            requiredBlocks: ['repeat'],
          ).configurationError,
          isNotNull,
        );
      },
    );
  });

  group('ProgrammingEngine interpreter', () {
    test(
      'repeat reevaluates nested branches and records immutable snapshots',
      () {
        final result = run([
          block(
            'repeat',
            id: 'loop',
            count: 3,
            body: [
              block(
                'if',
                id: 'check',
                body: [block('forward', id: 'move')],
              ),
            ],
          ),
        ], mission: board(collectibles: [const GridPoint(x: 0, y: 3)]));

        expect(result.reachedGoal, isTrue);
        expect(result.instructionCount, 9);
        expect(result.steps.map((step) => step.command), [
          'repeat',
          'if',
          'forward',
          'repeat',
          'if',
          'forward',
          'repeat',
          'if',
          'forward',
        ]);
        expect(result.steps[0].collected, isEmpty);
        expect(result.steps[2].collected, {const GridPoint(x: 0, y: 3)});
        expect(result.steps[2].blockId, 'move');
        expect(result.steps[3].iteration, 2);
        expect(result.steps[1].conditionResult, isTrue);
        expect(() => result.steps[2].collected.clear(), throwsUnsupportedError);
      },
    );

    test('collision stops at last valid tile without running later blocks', () {
      final result = run(
        moves(['forward', 'forward', 'right']),
        mission: board(obstacles: [const GridPoint(x: 0, y: 2)]),
      );

      expect(result.hitObstacle, isTrue);
      expect(result.hitBoundary, isFalse);
      expect(result.reachedGoal, isFalse);
      expect((result.x, result.y, result.direction), (0, 3, 0));
      expect(result.steps.length, 2);
      expect(result.steps.last.hitObstacle, isTrue);
      expect(result.error, contains('rintangan'));
    });

    test('board boundary collision and overshooting the goal fail', () {
      final result = run(moves(List.filled(6, 'forward')));
      expect((result.x, result.y), (0, 0));
      expect(result.hitBoundary, isTrue);
      expect(result.steps.length, 5);
      expect(result.reachedGoal, isFalse);
      expect(
        run(moves(['forward', 'forward', 'forward', 'forward'])).reachedGoal,
        isFalse,
      );
    });

    test('relative path sensors choose correct branch and avoid obstacles', () {
      final result = run(
        [
          block(
            'if_else',
            condition: 'path_ahead',
            body: [block('forward')],
            elseBody: [block('right')],
          ),
          block('if', condition: 'path_left', body: [block('hello')]),
          block('if', condition: 'path_right', body: [block('forward')]),
        ],
        mission: board(
          obstacles: [const GridPoint(x: 0, y: 3)],
          goalX: 0,
          goalY: 4,
        ),
      );

      expect(result.error, isNull);
      expect(result.reachedGoal, isTrue);
      expect(result.direction, 1);
      expect(
        result.steps
            .where((step) => step.isControl)
            .map((step) => step.conditionResult),
        [false, false, false],
      );
    });

    test(
      'while conditions change with current state and finish with false trace',
      () {
        final result = run([
          block(
            'while',
            id: 'while',
            condition: 'path_ahead',
            body: [block('forward')],
          ),
        ], mission: board(goalY: 0));

        expect(result.reachedGoal, isTrue);
        expect(result.steps.length, 9);
        expect(result.steps.last.command, 'while');
        expect(result.steps.last.conditionResult, isFalse);
        expect(result.steps.last.iteration, 5);
      },
    );

    test('all pickups and final goal are necessary for success', () {
      final result = run(
        moves(['forward', 'forward', 'forward']),
        mission: board(collectibles: [const GridPoint(x: 4, y: 4)]),
      );
      expect(result.reachedGoal, isFalse);
      expect(result.missingCollectibles, {const GridPoint(x: 4, y: 4)});
      expect(result.error, contains('Kumpulkan'));
    });

    test(
      'auto-picks start and goal tiles, item_here remains a tile sensor',
      () {
        final result = run(
          [
            block('if', condition: 'item_here', body: [block('hello')]),
            ...moves(['forward', 'forward', 'forward']),
            block('if', condition: 'goal_reached', body: [block('hello')]),
          ],
          mission: board(
            collectibles: [
              const GridPoint(x: 0, y: 4),
              const GridPoint(x: 0, y: 1),
            ],
          ),
        );
        expect(result.reachedGoal, isTrue);
        expect(result.collected.length, 2);
        expect(result.steps.first.conditionResult, isTrue);
        expect(result.steps[result.steps.length - 2].conditionResult, isTrue);
      },
    );

    test(
      'required controls must execute rather than hide inside an unused branch',
      () {
        final result = run([
          block(
            'if',
            condition: 'goal_reached',
            body: [
              block('repeat', count: 1, body: [block('hello')]),
            ],
          ),
          ...moves(['forward', 'forward', 'forward']),
        ], mission: board(requiredBlocks: ['repeat']));
        expect(result.reachedGoal, isFalse);
        expect(result.error, contains('repeat'));
        expect(result.executedBlocks, isNot(contains('repeat')));
      },
    );

    test(
      'validates all branches before moving or picking up the starting item',
      () {
        final result = run([
          block('forward'),
          block('if', condition: 'goal_reached', body: [block('teleport')]),
        ], mission: board(collectibles: [const GridPoint(x: 0, y: 4)]));
        expect(result.steps, isEmpty);
        expect(result.collected, isEmpty);
        expect(result.instructionCount, 0);
        expect((result.x, result.y), (0, 4));
        expect(result.error, contains('teleport'));
      },
    );

    test(
      'rejects forbidden children, conditions, repeats, depth and node overflow',
      () {
        final invalidPrograms = [
          [
            block('forward', body: [block('hello')]),
          ],
          [
            block('if', elseBody: [block('hello')]),
          ],
          [block('if', condition: 'javascript')],
          [block('repeat', count: 0)],
          [block('repeat', count: 21)],
        ];
        for (final program in invalidPrograms) {
          expect(run(program).steps, isEmpty);
          expect(run(program).error, isNotNull);
        }
        final deep = [
          block(
            'repeat',
            body: [
              block('repeat', body: [block('hello')]),
            ],
          ),
        ];
        expect(
          run(deep, mission: board(maxNestingDepth: 2)).error,
          contains('bersarang'),
        );
        expect(
          run(deep, mission: board(maxBlocks: 2)).error,
          contains('maksimal'),
        );
        expect(
          run([
            block('right'),
          ], mission: board(allowedBlocks: ['forward'])).error,
          contains('tidak diizinkan'),
        );
      },
    );

    test(
      'instruction budget stops nested loops at deterministic last trace',
      () {
        final result = run([
          block('repeat', count: 20, body: [block('hello')]),
        ], mission: board(maxInstructions: 5));
        expect(result.instructionCount, 5);
        expect(result.steps.map((step) => step.command), [
          'repeat',
          'hello',
          'repeat',
          'hello',
          'repeat',
        ]);
        expect(result.error, contains('5 instruksi'));
      },
    );

    test('empty true while terminates even without a primitive body', () {
      final result = run([
        block('while', condition: 'path_ahead'),
      ], mission: board(maxLoopIterations: 3));
      expect(result.instructionCount, 4);
      expect(result.steps.length, 4);
      expect(result.error, contains('3 pengulangan'));
    });

    test('empty repeat respects the per-block loop budget', () {
      final result = run([
        block('repeat', count: 4),
      ], mission: board(maxLoopIterations: 2));
      expect(result.steps.length, 2);
      expect(result.error, contains('2 pengulangan'));
    });

    test('fallback trace paths distinguish nested branches', () {
      final result = run([
        block(
          'if_else',
          condition: 'goal_reached',
          elseBody: [block('forward')],
        ),
      ]);
      expect(result.steps.map((step) => step.blockId), ['0', '0.else_body.0']);
    });
  });

  group('Five playable Programming Lab missions', () {
    test('mission 1 introduces sequential movement', () {
      expect(run(moves(['forward', 'forward', 'forward'])).reachedGoal, isTrue);
    });

    test('mission 2 follows an obstacle detour', () {
      final mission = board(
        goalX: 2,
        goalY: 2,
        obstacles: [
          const GridPoint(x: 0, y: 3),
          const GridPoint(x: 1, y: 3),
          const GridPoint(x: 3, y: 3),
        ],
      );
      expect(
        run(
          moves(['right', 'forward', 'forward', 'left', 'forward', 'forward']),
          mission: mission,
        ).reachedGoal,
        isTrue,
      );
    });

    test('mission 3 collects all items including the goal tile', () {
      final mission = board(
        goalX: 3,
        goalY: 1,
        obstacles: [
          const GridPoint(x: 1, y: 3),
          const GridPoint(x: 2, y: 3),
          const GridPoint(x: 1, y: 2),
        ],
        collectibles: [
          const GridPoint(x: 0, y: 3),
          const GridPoint(x: 0, y: 1),
          const GridPoint(x: 3, y: 1),
        ],
      );
      final result = run(
        moves([
          'forward',
          'forward',
          'forward',
          'right',
          'forward',
          'forward',
          'forward',
        ]),
        mission: mission,
      );
      expect(result.reachedGoal, isTrue);
      expect(result.collected.length, 3);
    });

    test('mission 4 fits the staircase in five authored blocks', () {
      final mission = board(
        goalX: 4,
        goalY: 0,
        obstacles: [
          const GridPoint(x: 0, y: 2),
          const GridPoint(x: 1, y: 1),
          const GridPoint(x: 2, y: 0),
          const GridPoint(x: 2, y: 4),
          const GridPoint(x: 3, y: 3),
        ],
        allowedBlocks: ['forward', 'left', 'right', 'repeat'],
        requiredBlocks: ['repeat'],
        maxBlocks: 5,
      );
      final program = [
        block(
          'repeat',
          count: 4,
          body: moves(['forward', 'right', 'forward', 'left']),
        ),
      ];
      expect(run(program, mission: mission).reachedGoal, isTrue);
      expect(ProgrammingEngine.validateMission(mission), isNull);
    });

    test('mission 5 combines while and changing if/else conditions', () {
      final mission = board(
        goalX: 4,
        goalY: 0,
        obstacles: [
          for (var x = 1; x < 5; x++)
            for (var y = 1; y < 5; y++) GridPoint(x: x, y: y),
        ],
        collectibles: [const GridPoint(x: 4, y: 0)],
        allowedBlocks: ['forward', 'left', 'right', 'if', 'if_else', 'while'],
        requiredBlocks: ['while', 'if_else'],
        maxBlocks: 5,
      );
      final program = [
        block(
          'while',
          condition: 'items_remaining',
          body: [
            block(
              'if_else',
              condition: 'path_ahead',
              body: [block('forward')],
              elseBody: [block('right')],
            ),
          ],
        ),
      ];
      final result = run(program, mission: mission);
      expect(result.reachedGoal, isTrue);
      expect(result.hitObstacle, isFalse);
      expect(
        result.steps
            .where((step) => step.command == 'if_else')
            .map((step) => step.conditionResult),
        containsAll([true, false]),
      );
      expect(result.steps.last.conditionResult, isFalse);
      expect(ProgrammingEngine.validateMission(mission), isNull);
    });
  });

  group('Mission route validation', () {
    test(
      'solver collects detour items and returns a runnable shortest route',
      () {
        final mission = board(
          goalX: 0,
          goalY: 3,
          collectibles: [const GridPoint(x: 1, y: 4)],
        );
        final solution = ProgrammingEngine.solve(mission);
        expect(solution, isNotNull);
        expect(run(moves(solution!), mission: mission).reachedGoal, isTrue);
        expect(solution.length, 6);
      },
    );

    test('rejects isolated pickups and missions with no way to turn', () {
      final mission = board(
        obstacles: [const GridPoint(x: 1, y: 0), const GridPoint(x: 0, y: 1)],
        goalX: 4,
        goalY: 4,
        collectibles: [const GridPoint(x: 0, y: 0)],
      );
      expect(ProgrammingEngine.validateMission(mission), isNotNull);
      expect(
        ProgrammingEngine.solve(
          board(goalX: 2, goalY: 2, allowedBlocks: ['forward']),
        ),
        isNull,
      );
    });
  });

  group('Native control-flow code previews', () {
    final program = [
      block(
        'repeat',
        count: 3,
        body: [
          block(
            'while',
            condition: 'items_remaining',
            body: [
              block(
                'if_else',
                condition: 'path_ahead',
                body: [block('forward')],
                elseBody: [block('right')],
              ),
            ],
          ),
        ],
      ),
    ];

    test('Python preserves nesting and emits valid empty suites', () {
      final code = ProgrammingCodeGenerator.generate(program, 'Python');
      expect(
        code,
        contains('for i0 in range(3):\n  while robot.items_remaining():'),
      );
      expect(
        code,
        contains('    if robot.path_ahead():\n      robot.move_forward()'),
      );
      expect(code, contains('    else:\n      robot.turn_right()'));
      expect(
        ProgrammingCodeGenerator.generate([block('if')], 'python'),
        contains('if robot.path_ahead():\n  pass'),
      );
    });

    test('Dart uses structured for, while and if/else statements', () {
      final code = ProgrammingCodeGenerator.generate(program, 'dart');
      expect(code, contains('for (var i0 = 0; i0 < 3; i0++) {'));
      expect(code, contains('while (robot.itemsRemaining()) {'));
      expect(code, contains('if (robot.pathAhead()) {'));
      expect(code, contains('robot.moveForward();'));
      expect(code, contains('} else {'));
      expect(code, contains('void main() {'));
      expect('}'.allMatches(code).length, 5);
    });

    test('PHP uses its own loop variables, object calls and syntax', () {
      final code = ProgrammingCodeGenerator.generate(program, 'php');
      expect(code, startsWith('<?php\n'));
      expect(code, contains(r'for ($i0 = 0; $i0 < 3; $i0++) {'));
      expect(code, contains(r'while ($robot->itemsRemaining()) {'));
      expect(code, contains(r'$robot->moveForward();'));
    });

    test('unrecognized language and code-like conditions are rejected', () {
      expect(
        () => ProgrammingCodeGenerator.generate(program, 'javascript'),
        throwsArgumentError,
      );
      expect(
        () => ProgrammingCodeGenerator.generate([
          block('if', condition: 'true); runEvil(); if (true'),
        ], 'php'),
        throwsArgumentError,
      );
    });
  });
}
