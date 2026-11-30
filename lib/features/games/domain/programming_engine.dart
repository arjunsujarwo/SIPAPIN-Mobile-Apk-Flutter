import 'dart:math' as math;
import 'dart:typed_data';

import 'programming_program.dart';

class ProgrammingStep {
  ProgrammingStep({
    required this.command,
    required this.blockId,
    required this.x,
    required this.y,
    required this.direction,
    required Set<GridPoint> collected,
    this.conditionResult,
    this.iteration,
    this.hitBoundary = false,
    this.hitObstacle = false,
  }) : collected = Set.unmodifiable(collected);

  final String command;
  final String blockId;

  final int x;
  final int y;
  final int direction;

  final Set<GridPoint> collected;

  final bool? conditionResult;
  final int? iteration;

  final bool hitBoundary;
  final bool hitObstacle;

  bool get isControl {
    return const {
      'repeat',
      'if',
      'if_else',
      'while',
      'repeat_until',
    }.contains(command);
  }
}

class ProgrammingRunResult {
  ProgrammingRunResult({
    required this.x,
    required this.y,
    required this.direction,
    required this.reachedGoal,
    required this.hitBoundary,
    required this.hitObstacle,
    required this.instructionCount,
    required List<ProgrammingStep> steps,
    required Set<GridPoint> collected,
    required Set<GridPoint> missingCollectibles,
    required Set<String> executedBlocks,
    this.error,
  }) : steps = List.unmodifiable(steps),
       collected = Set.unmodifiable(collected),
       missingCollectibles = Set.unmodifiable(missingCollectibles),
       executedBlocks = Set.unmodifiable(executedBlocks);

  final int x;
  final int y;
  final int direction;

  final bool reachedGoal;
  final bool hitBoundary;
  final bool hitObstacle;

  final int instructionCount;

  final String? error;

  final List<ProgrammingStep> steps;

  final Set<GridPoint> collected;
  final Set<GridPoint> missingCollectibles;
  final Set<String> executedBlocks;

  int get executedSteps => steps.length;

  bool get success => reachedGoal && error == null;
}

class ProgrammingEvaluation {
  const ProgrammingEvaluation({
    required this.success,
    required this.totalScore,
    required this.stars,
    required this.correctnessScore,
    required this.efficiencyScore,
    required this.collectibleScore,
    required this.noHintBonus,
    required this.authoredBlockCount,
    required this.instructionCount,
    required this.collectedCount,
    required this.totalCollectibles,
    required this.feedback,
    required this.learningPoints,
  });

  final bool success;
  final int totalScore;
  final int stars;

  final int correctnessScore;
  final int efficiencyScore;
  final int collectibleScore;
  final int noHintBonus;

  final int authoredBlockCount;
  final int instructionCount;

  final int collectedCount;
  final int totalCollectibles;

  final String feedback;
  final List<String> learningPoints;

  String get starText {
    if (stars <= 0) {
      return '☆☆☆';
    }

    if (stars == 1) {
      return '★☆☆';
    }

    if (stars == 2) {
      return '★★☆';
    }

    return '★★★';
  }
}

abstract final class ProgrammingEngine {
  static const _dx = [0, 1, 0, -1];
  static const _dy = [-1, 0, 1, 0];

  static const _maxSearchStates = 50000;

  static String? validateProgram({
    required ProgrammingBoard board,
    required List<ProgrammingBlock> program,
  }) {
    final configurationError = board.configurationError;

    if (configurationError != null) {
      return configurationError;
    }

    if (program.isEmpty) {
      return 'Tambahkan minimal satu blok sebelum menjalankan program.';
    }

    var count = 0;

    String? visit(List<ProgrammingBlock> blocks, int depth) {
      if (blocks.isNotEmpty && depth > board.maxNestingDepth) {
        return 'Program maksimal '
            '${board.maxNestingDepth} tingkat blok bersarang.';
      }

      for (final block in blocks) {
        count++;

        if (count > board.maxBlocks) {
          return 'Program maksimal ${board.maxBlocks} blok.';
        }

        if (!ProgrammingBlock.types.contains(block.type)) {
          return 'Blok "${block.type}" tidak dikenal.';
        }

        if (!board.allowedBlocks.contains(block.type)) {
          return 'Blok "${block.type}" tidak diizinkan dalam misi ini.';
        }

        if (block.type == 'repeat') {
          if (block.count < 1 || block.count > 20) {
            return 'Jumlah pengulangan harus antara 1 dan 20.';
          }
        }

        if (const {
          'if',
          'if_else',
          'while',
          'repeat_until',
        }.contains(block.type)) {
          if (!ProgrammingBlock.conditions.contains(block.condition)) {
            return 'Kondisi "${block.condition}" tidak dikenal.';
          }
        }

        if (!block.isControl && block.body.isNotEmpty) {
          return 'Susunan isi blok "${block.type}" tidak valid.';
        }

        if (block.type != 'if_else' && block.elseBody.isNotEmpty) {
          return 'Susunan else pada blok "${block.type}" tidak valid.';
        }

        final bodyError = visit(block.body, depth + 1);

        if (bodyError != null) {
          return bodyError;
        }

        final elseError = visit(block.elseBody, depth + 1);

        if (elseError != null) {
          return elseError;
        }
      }

      return null;
    }

    return visit(program, 1);
  }

  static ProgrammingRunResult run({
    required ProgrammingBoard board,
    required List<ProgrammingBlock> program,
  }) {
    var x = board.startX;
    var y = board.startY;
    var direction = board.direction;

    var error = validateProgram(board: board, program: program);

    var hitBoundary = false;
    var hitObstacle = false;

    var instructions = 0;

    final steps = <ProgrammingStep>[];

    final collected = <GridPoint>{};

    final executed = <String>{};

    final obstacles = board.obstacles.toSet();

    final items = board.collectibles.toSet();

    void pickUp() {
      final point = GridPoint(x: x, y: y);

      if (items.contains(point)) {
        collected.add(point);
      }
    }

    bool pathOpen(int facing) {
      final nextX = x + _dx[facing];
      final nextY = y + _dy[facing];

      return board.contains(nextX, nextY) &&
          !obstacles.contains(GridPoint(x: nextX, y: nextY));
    }

    bool evaluateCondition(String condition) {
      switch (condition) {
        case 'path_ahead':
          return pathOpen(direction);

        case 'path_left':
          return pathOpen((direction + 3) % 4);

        case 'path_right':
          return pathOpen((direction + 1) % 4);

        case 'goal_reached':
          return x == board.goalX &&
              y == board.goalY &&
              collected.length == items.length;

        case 'item_here':
          return items.contains(GridPoint(x: x, y: y));

        case 'items_remaining':
          return collected.length < items.length;

        case 'obstacle_ahead':
          final nextX = x + _dx[direction];
          final nextY = y + _dy[direction];

          return !board.contains(nextX, nextY) ||
              obstacles.contains(GridPoint(x: nextX, y: nextY));

        default:
          return false;
      }
    }

    bool consumeInstruction() {
      if (instructions >= board.maxInstructions) {
        error =
            'Program dihentikan: batas '
            '${board.maxInstructions} instruksi tercapai.';
        return false;
      }

      instructions++;
      return true;
    }

    void record(
      ProgrammingBlock block,
      String path, {
      bool? conditionResult,
      int? iteration,
    }) {
      executed.add(block.type);

      steps.add(
        ProgrammingStep(
          command: block.type,
          blockId: block.id ?? path,
          x: x,
          y: y,
          direction: direction,
          collected: collected,
          conditionResult: conditionResult,
          iteration: iteration,
          hitBoundary: hitBoundary,
          hitObstacle: hitObstacle,
        ),
      );
    }

    bool tryMoveTo(int nextX, int nextY) {
      if (!board.contains(nextX, nextY)) {
        hitBoundary = true;
        error =
            'Robot menabrak batas papan. '
            'Periksa arah atau kondisi jalur.';
        return false;
      }

      if (obstacles.contains(GridPoint(x: nextX, y: nextY))) {
        hitObstacle = true;
        error =
            'Robot menabrak rintangan. '
            'Gunakan belokan atau kondisi jalur.';
        return false;
      }

      x = nextX;
      y = nextY;
      pickUp();
      return true;
    }

    void execute(List<ProgrammingBlock> blocks, String parentPath) {
      for (var index = 0; index < blocks.length && error == null; index++) {
        final block = blocks[index];

        final path = parentPath.isEmpty ? '$index' : '$parentPath.$index';

        if (block.type == 'repeat') {
          for (
            var iteration = 1;
            iteration <= block.count && error == null;
            iteration++
          ) {
            if (iteration > board.maxLoopIterations) {
              error =
                  'Program dihentikan: batas '
                  '${board.maxLoopIterations} pengulangan tercapai.';
              break;
            }

            if (!consumeInstruction()) {
              break;
            }

            record(block, path, iteration: iteration);

            execute(block.body, '$path.body');
          }

          continue;
        }

        if (block.type == 'while' || block.type == 'repeat_until') {
          var iteration = 0;

          while (error == null) {
            if (!consumeInstruction()) {
              break;
            }

            final conditionResult = evaluateCondition(block.condition);

            record(
              block,
              path,
              conditionResult: conditionResult,
              iteration: iteration + 1,
            );

            final shouldBreak = block.type == 'while'
                ? !conditionResult
                : conditionResult;

            if (shouldBreak) {
              break;
            }

            if (iteration >= board.maxLoopIterations) {
              error =
                  'Program dihentikan: batas '
                  '${board.maxLoopIterations} pengulangan tercapai.';
              break;
            }

            iteration++;

            execute(block.body, '$path.body');
          }

          continue;
        }

        if (!consumeInstruction()) {
          break;
        }

        if (block.type == 'if' || block.type == 'if_else') {
          final conditionResult = evaluateCondition(block.condition);

          record(block, path, conditionResult: conditionResult);

          if (conditionResult) {
            execute(block.body, '$path.body');
          } else if (block.type == 'if_else') {
            execute(block.elseBody, '$path.else_body');
          }

          continue;
        }

        switch (block.type) {
          case 'forward':
            final nextX = x + _dx[direction];
            final nextY = y + _dy[direction];
            tryMoveTo(nextX, nextY);
            break;

          case 'backward':
            final backwardDirection = (direction + 2) % 4;
            final nextX = x + _dx[backwardDirection];
            final nextY = y + _dy[backwardDirection];
            tryMoveTo(nextX, nextY);
            break;

          case 'left':
            direction = (direction + 3) % 4;
            break;

          case 'right':
            direction = (direction + 1) % 4;
            break;

          case 'turn_around':
            direction = (direction + 2) % 4;
            break;

          case 'hello':
          case 'wait':
            break;
        }

        record(block, path);
      }
    }

    if (error == null) {
      pickUp();
      execute(program, '');
    }

    final missingItems = items.difference(collected);

    final missingBlocks = board.requiredBlocks.toSet().difference(executed);

    final atGoal = x == board.goalX && y == board.goalY;

    if (error == null && atGoal && missingItems.isNotEmpty) {
      error =
          'Kumpulkan '
          '${missingItems.length} benda '
          'yang tersisa sebelum menyelesaikan misi.';
    }

    if (error == null && atGoal && missingBlocks.isNotEmpty) {
      error =
          'Gunakan blok wajib: '
          '${missingBlocks.join(', ')}.';
    }

    return ProgrammingRunResult(
      x: x,
      y: y,
      direction: direction,
      reachedGoal:
          error == null &&
          atGoal &&
          missingItems.isEmpty &&
          missingBlocks.isEmpty,
      hitBoundary: hitBoundary,
      hitObstacle: hitObstacle,
      instructionCount: instructions,
      error: error,
      steps: steps,
      collected: collected,
      missingCollectibles: missingItems,
      executedBlocks: executed,
    );
  }

  static int authoredBlockCount(List<ProgrammingBlock> program) {
    var total = 0;

    void visit(List<ProgrammingBlock> blocks) {
      for (final block in blocks) {
        total++;
        visit(block.body);
        visit(block.elseBody);
      }
    }

    visit(program);
    return total;
  }

  static ProgrammingEvaluation evaluateSolution({
    required ProgrammingBoard board,
    required List<ProgrammingBlock> program,
    required ProgrammingRunResult result,
    bool usedHint = false,
    int? bestKnownBlockCount,
  }) {
    final blockCount = authoredBlockCount(program);

    final success = result.success;
    final correctnessScore = success ? 50 : 0;

    var collectibleScore = 0;

    if (board.collectibles.isEmpty) {
      collectibleScore = success ? 10 : 0;
    } else {
      final ratio = result.collected.length / board.collectibles.length;

      collectibleScore = (ratio * 10).round().clamp(0, 10);
    }

    var efficiencyScore = 0;

    if (success) {
      final benchmark = _efficiencyBenchmark(
        board: board,
        currentBlockCount: blockCount,
        bestKnownBlockCount: bestKnownBlockCount,
      );

      if (blockCount <= benchmark) {
        efficiencyScore = 30;
      } else {
        final ratio = benchmark / blockCount;

        efficiencyScore = (30 * ratio).round().clamp(5, 30);
      }
    }

    final noHintBonus = success && !usedHint ? 10 : 0;

    final totalScore =
        (correctnessScore + efficiencyScore + collectibleScore + noHintBonus)
            .clamp(0, 100);

    final stars = _starsForScore(success: success, score: totalScore);

    final feedback = _buildFeedback(
      board: board,
      program: program,
      result: result,
      blockCount: blockCount,
      bestKnownBlockCount: bestKnownBlockCount,
      usedHint: usedHint,
      score: totalScore,
    );

    final learningPoints = _buildLearningPoints(
      board: board,
      program: program,
      result: result,
    );

    return ProgrammingEvaluation(
      success: success,
      totalScore: totalScore,
      stars: stars,
      correctnessScore: correctnessScore,
      efficiencyScore: efficiencyScore,
      collectibleScore: collectibleScore,
      noHintBonus: noHintBonus,
      authoredBlockCount: blockCount,
      instructionCount: result.instructionCount,
      collectedCount: result.collected.length,
      totalCollectibles: board.collectibles.length,
      feedback: feedback,
      learningPoints: learningPoints,
    );
  }

  static int _efficiencyBenchmark({
    required ProgrammingBoard board,
    required int currentBlockCount,
    int? bestKnownBlockCount,
  }) {
    if (bestKnownBlockCount != null && bestKnownBlockCount > 0) {
      return bestKnownBlockCount;
    }

    final primitiveSolution = solve(board);

    if (primitiveSolution == null || primitiveSolution.isEmpty) {
      return math.max(1, currentBlockCount);
    }

    return math.max(1, primitiveSolution.length);
  }

  static int _starsForScore({required bool success, required int score}) {
    if (!success) {
      return 0;
    }

    if (score >= 90) {
      return 3;
    }

    if (score >= 70) {
      return 2;
    }

    return 1;
  }

  static String _buildFeedback({
    required ProgrammingBoard board,
    required List<ProgrammingBlock> program,
    required ProgrammingRunResult result,
    required int blockCount,
    required int? bestKnownBlockCount,
    required bool usedHint,
    required int score,
  }) {
    if (result.hitObstacle) {
      return 'Karakter menabrak rintangan. '
          'Periksa arah gerak sebelum menggunakan blok Maju atau Mundur.';
    }

    if (result.hitBoundary) {
      return 'Karakter keluar dari batas papan. '
          'Periksa arah karakter sebelum bergerak.';
    }

    if (result.missingCollectibles.isNotEmpty) {
      return 'Karakter sudah mendekati tujuan, tetapi masih ada '
          '${result.missingCollectibles.length} permata yang belum dikumpulkan.';
    }

    if (!result.reachedGoal) {
      if (result.error != null) {
        return result.error!;
      }

      return 'Program berhasil dijalankan, tetapi karakter belum mencapai bendera.';
    }

    if (bestKnownBlockCount != null &&
        bestKnownBlockCount > 0 &&
        blockCount > bestKnownBlockCount) {
      return 'Misi berhasil! Programmu menggunakan $blockCount blok. '
          'Best solution saat ini menggunakan $bestKnownBlockCount blok.';
    }

    if (usedHint) {
      return 'Misi berhasil dengan score $score/100. '
          'Kamu menggunakan hint, jadi bonus No Hint tidak diberikan.';
    }

    if (score >= 90) {
      return 'Excellent! Program berhasil, rutenya efisien, dan kamu menyelesaikan misi tanpa bantuan hint.';
    }

    if (score >= 70) {
      return 'Misi berhasil! Solusimu sudah benar. Coba cari susunan blok yang lebih ringkas untuk meningkatkan score.';
    }

    return 'Misi berhasil. Program sudah benar, tetapi masih dapat dioptimalkan.';
  }

  static List<String> _buildLearningPoints({
    required ProgrammingBoard board,
    required List<ProgrammingBlock> program,
    required ProgrammingRunResult result,
  }) {
    final points = <String>[];

    bool containsType(List<ProgrammingBlock> blocks, String type) {
      for (final block in blocks) {
        if (block.type == type) {
          return true;
        }

        if (containsType(block.body, type)) {
          return true;
        }

        if (containsType(block.elseBody, type)) {
          return true;
        }
      }

      return false;
    }

    if (containsType(program, 'forward') || containsType(program, 'backward')) {
      points.add('Urutan instruksi menentukan jalur yang dijalankan karakter.');
    }

    if (containsType(program, 'repeat') ||
        containsType(program, 'repeat_until')) {
      points.add('Loop membantu mengurangi perintah yang berulang.');
    }

    if (containsType(program, 'if') ||
        containsType(program, 'if_else') ||
        containsType(program, 'while')) {
      points.add(
        'Percabangan dan kondisi membuat program bisa mengambil keputusan.',
      );
    }

    if (board.collectibles.isNotEmpty &&
        result.collected.length == board.collectibles.length) {
      points.add(
        'Objective program tidak hanya mencapai tujuan, tetapi juga memenuhi seluruh requirement misi.',
      );
    }

    if (result.success) {
      points.add(
        'Program yang benar belum tentu paling efisien; jumlah blok juga dapat dioptimalkan.',
      );
    }

    if (points.isEmpty) {
      points.add(
        'Susun algoritma sebagai urutan langkah yang jelas dan terukur.',
      );
    }

    return points;
  }

  static String? validateMission(ProgrammingBoard board) {
    final error = board.configurationError;

    if (error != null) {
      return error;
    }

    if (board.width < 3 || board.height < 3) {
      return 'Ukuran papan misi harus antara 3 dan 12 petak.';
    }

    if (board.startX == board.goalX && board.startY == board.goalY) {
      return 'Posisi awal dan tujuan misi harus berbeda.';
    }

    if (solve(board) == null) {
      return 'Tidak ada rute dalam batas pencarian dan instruksi untuk mencapai tujuan.';
    }

    return null;
  }

  static List<String>? solve(ProgrammingBoard board) {
    if (board.configurationError != null) {
      return null;
    }

    final items = <GridPoint, int>{
      for (var i = 0; i < board.collectibles.length; i++)
        board.collectibles[i]: i,
    };

    final obstacles = board.obstacles.toSet();

    final stateCount = board.width * board.height * 4;

    int encode(int x, int y, int direction, int mask) {
      return mask * stateCount + (y * board.width + x) * 4 + direction;
    }

    int addItem(int mask, int x, int y) {
      final index = items[GridPoint(x: x, y: y)];

      if (index == null) {
        return mask;
      }

      return mask | (1 << index);
    }

    final initial = encode(
      board.startX,
      board.startY,
      board.direction,
      addItem(0, board.startX, board.startY),
    );

    final totalStates = stateCount * (1 << items.length);

    if (totalStates > _maxSearchStates) {
      return null;
    }

    final queue = Uint32List(totalStates);

    final parents = Int32List(totalStates);

    final visited = Uint8List(totalStates);

    queue[0] = initial;
    visited[initial] = 1;
    parents[initial] = -1;

    var head = 0;
    var tail = 1;

    var layerEnd = 1;
    var depth = 0;

    const commands = ['forward', 'left', 'right'];

    final allItems = (1 << items.length) - 1;

    while (head < tail) {
      if (head == layerEnd) {
        depth++;
        layerEnd = tail;
      }

      final state = queue[head++];

      final mask = state ~/ stateCount;
      final location = state % stateCount;

      final direction = location % 4;
      final tile = location ~/ 4;

      final x = tile % board.width;
      final y = tile ~/ board.width;

      if (x == board.goalX && y == board.goalY && mask == allItems) {
        final route = <String>[];
        var cursor = state;

        while (cursor != initial) {
          final link = parents[cursor] - 1;
          route.add(commands[link % 3]);
          cursor = link ~/ 3;
        }

        return route.reversed.toList();
      }

      if (depth >= board.maxInstructions) {
        continue;
      }

      for (
        var commandIndex = 0;
        commandIndex < commands.length;
        commandIndex++
      ) {
        final command = commands[commandIndex];

        if (!board.allowedBlocks.contains(command)) {
          continue;
        }

        var nextX = x;
        var nextY = y;
        var facing = direction;

        if (command == 'forward') {
          nextX += _dx[facing];
          nextY += _dy[facing];

          if (!board.contains(nextX, nextY) ||
              obstacles.contains(GridPoint(x: nextX, y: nextY))) {
            continue;
          }
        } else {
          facing = (facing + (command == 'left' ? 3 : 1)) % 4;
        }

        final next = encode(nextX, nextY, facing, addItem(mask, nextX, nextY));

        if (visited[next] == 1) {
          continue;
        }

        visited[next] = 1;
        parents[next] = state * 3 + commandIndex + 1;
        queue[tail++] = next;
      }
    }

    return null;
  }
}
