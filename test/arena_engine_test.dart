import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/domain/arena_engine.dart';

const allCommands = ['forward', 'left', 'right', 'hello'];

ArenaRunResult run(
  List<String> program, {
  int size = 3,
  int startX = 0,
  int startY = 0,
  int direction = 1,
  int goalX = 2,
  int goalY = 0,
  List<String> allowedBlocks = allCommands,
}) => ArenaEngine.run(
  size: size,
  startX: startX,
  startY: startY,
  direction: direction,
  goalX: goalX,
  goalY: goalY,
  allowedBlocks: allowedBlocks,
  program: program,
);

void main() {
  group('ArenaEngine.run', () {
    test('executes turns, forward moves, and greetings in order', () {
      final result = run([
        'right',
        'forward',
        'hello',
        'left',
        'forward',
        'forward',
      ], goalY: 1);

      expect(result.reachedGoal, isTrue);
      expect(result.error, isNull);
      expect((result.x, result.y, result.direction), (2, 1, 1));
      expect(result.executedSteps, 6);
      expect(result.steps[2].command, 'hello');
      expect((result.steps[2].x, result.steps[2].y), (0, 1));
    });

    test('stops at boundary without executing the remaining commands', () {
      final result = run(['forward', 'right'], direction: 0);

      expect(result.hitBoundary, isTrue);
      expect(result.reachedGoal, isFalse);
      expect(result.error, isNotNull);
      expect((result.x, result.y, result.direction), (0, 0, 0));
      expect(result.executedSteps, 1);
      expect(result.steps.single.hitBoundary, isTrue);
    });

    test('cannot succeed by passing the goal and continuing off the board', () {
      final result = run(['forward', 'forward', 'forward']);

      expect((result.x, result.y), (2, 0));
      expect(result.reachedGoal, isFalse);
      expect(result.hitBoundary, isTrue);
      expect(result.executedSteps, 3);
    });

    test('requires the final position to be the goal', () {
      final result = run(['forward', 'forward'], goalX: 1);

      expect(result.reachedGoal, isFalse);
      expect(result.hitBoundary, isFalse);
      expect(result.error, isNull);
    });

    test('wraps left and right turns across north', () {
      final left = run(['left'], direction: 0);
      final right = run(['right'], direction: 3);

      expect(left.direction, 3);
      expect(right.direction, 0);
    });

    test('moves in each cardinal direction using screen coordinates', () {
      const positions = [(1, 0), (2, 1), (1, 2), (0, 1)];
      for (var direction = 0; direction < 4; direction++) {
        final result = run(
          ['forward'],
          startX: 1,
          startY: 1,
          direction: direction,
        );
        expect((result.x, result.y), positions[direction]);
        expect(result.hitBoundary, isFalse);
      }
    });

    test('rejects disallowed commands before making any movement', () {
      final result = run(['forward', 'right'], allowedBlocks: ['forward']);

      expect(result.error, contains('tidak diizinkan'));
      expect(result.executedSteps, 0);
      expect((result.x, result.y), (0, 0));
    });

    test('rejects unknown commands before making any movement', () {
      final result = run(['forward', 'teleport']);

      expect(result.error, contains('tidak dikenal'));
      expect(result.executedSteps, 0);
    });

    test('rejects empty programs and programs over the limit', () {
      expect(run([]).error, isNotNull);
      final result = run(List.filled(101, 'hello'));
      expect(result.error, contains('100'));
      expect(result.executedSteps, 0);
    });

    test('accepts a program exactly at the limit', () {
      final result = run([...List.filled(98, 'hello'), 'forward', 'forward']);

      expect(result.reachedGoal, isTrue);
      expect(result.executedSteps, ArenaEngine.maxProgramLength);
    });

    test('returns immutable execution steps', () {
      final result = run(['forward']);
      expect(() => result.steps.clear(), throwsUnsupportedError);
    });

    test('rejects invalid coordinates and direction without throwing', () {
      for (final result in [
        run(['forward'], startX: -1),
        run(['forward'], goalY: 3),
        run(['forward'], direction: 4),
        run(['forward'], size: 2),
        run(['forward'], size: 13),
        run(['forward'], goalX: 0),
        run(['forward'], allowedBlocks: []),
        run(['forward'], allowedBlocks: ['forward', 'jump']),
      ]) {
        expect(result.error, isNotNull);
        expect(result.executedSteps, 0);
        expect(result.reachedGoal, isFalse);
      }
    });
  });

  group('ArenaEngine mission validation and solver', () {
    List<String>? solve({
      int size = 3,
      int startX = 0,
      int startY = 0,
      int direction = 1,
      int goalX = 2,
      int goalY = 0,
      List<String> allowedBlocks = allCommands,
    }) => ArenaEngine.solve(
      size: size,
      startX: startX,
      startY: startY,
      direction: direction,
      goalX: goalX,
      goalY: goalY,
      allowedBlocks: allowedBlocks,
    );

    test('finds a shortest path and its program solves the mission', () {
      final solution = solve(goalX: 2, goalY: 2)!;

      expect(solution.length, 5);
      expect(run(solution, goalX: 2, goalY: 2).reachedGoal, isTrue);
    });

    test('solves a route using only forward and left turns', () {
      final solution = solve(
        direction: 0,
        goalX: 2,
        goalY: 2,
        allowedBlocks: ['forward', 'left'],
      )!;

      expect(solution.every(['forward', 'left'].contains), isTrue);
      expect(
        run(
          solution,
          direction: 0,
          goalX: 2,
          goalY: 2,
          allowedBlocks: ['forward', 'left'],
        ).reachedGoal,
        isTrue,
      );
    });

    test('detects unreachable finishes with a restricted command set', () {
      expect(solve(goalY: 1, allowedBlocks: ['forward']), isNull);
      expect(solve(allowedBlocks: ['left', 'right', 'hello']), isNull);
      expect(
        ArenaEngine.validateMission(
          size: 3,
          startX: 0,
          startY: 0,
          direction: 1,
          goalX: 2,
          goalY: 1,
          allowedBlocks: ['forward'],
        ),
        contains('tidak dapat dicapai'),
      );
    });

    test('rejects an identical start and finish', () {
      expect(solve(goalX: 0), isNull);
      expect(
        ArenaEngine.validateMission(
          size: 3,
          startX: 1,
          startY: 1,
          direction: 0,
          goalX: 1,
          goalY: 1,
          allowedBlocks: allCommands,
        ),
        contains('harus berbeda'),
      );
    });

    test('validates the largest board and ignores greetings when solving', () {
      final solution = solve(size: 12, goalX: 11, goalY: 11)!;

      expect(solution.length, 23);
      expect(solution, isNot(contains('hello')));
      expect(run(solution, size: 12, goalX: 11, goalY: 11).reachedGoal, isTrue);
      expect(
        ArenaEngine.validateMission(
          size: 12,
          startX: 0,
          startY: 0,
          direction: 1,
          goalX: 11,
          goalY: 11,
          allowedBlocks: allCommands,
        ),
        isNull,
      );
    });
  });
}
