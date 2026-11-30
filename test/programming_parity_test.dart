import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/domain/programming_engine.dart';
import 'package:si_learning/features/games/domain/programming_program.dart';

/// The database tests read this exact file too. These expectations lock both
/// runtimes to the same control-flow budgets, movement rules, and win criteria.
void main() {
  final fixture =
      jsonDecode(
            File('test/fixtures/programming_cases.json').readAsStringSync(),
          )
          as Map<String, dynamic>;

  group('Programming Lab Dart/PostgreSQL shared fixtures', () {
    for (final rawCase in fixture['cases'] as List) {
      final testCase = Map<String, dynamic>.from(rawCase as Map);
      test(testCase['name'] as String, () {
        final board = ProgrammingBoard.fromConfig(
          Map<String, dynamic>.from(testCase['board'] as Map),
        );
        final program = (testCase['program'] as List)
            .map(ProgrammingBlock.fromJson)
            .toList();
        expect(
          ProgrammingEngine.validateProgram(board: board, program: program),
          isNull,
          reason: 'Shared cases contain valid authored ASTs.',
        );

        final result = ProgrammingEngine.run(board: board, program: program);
        expect({
          'correct': result.reachedGoal,
          'x': result.x,
          'y': result.y,
          'direction': result.direction,
          'collected_count': result.collected.length,
          'instruction_count': result.instructionCount,
          'hit_boundary': result.hitBoundary,
          'hit_obstacle': result.hitObstacle,
        }, testCase['expected']);
      });
    }
  });
}
