/// One executed command, including a final command that hits the board edge.
/// Coordinates use an origin at the top left; directions are north, east,
/// south, and west (0 through 3).
class ArenaStep {
  const ArenaStep({
    required this.command,
    required this.x,
    required this.y,
    required this.direction,
    this.hitBoundary = false,
  });

  final String command;
  final int x;
  final int y;
  final int direction;
  final bool hitBoundary;
}

class ArenaRunResult {
  ArenaRunResult({
    required this.x,
    required this.y,
    required this.direction,
    required this.reachedGoal,
    required this.hitBoundary,
    required List<ArenaStep> steps,
    this.error,
  }) : steps = List.unmodifiable(steps);

  final int x;
  final int y;
  final int direction;
  final bool reachedGoal;
  final bool hitBoundary;
  final String? error;
  final List<ArenaStep> steps;

  int get executedSteps => steps.length;
}

/// Shared, deterministic simulator and mission validator. It has no Flutter,
/// storage, or network dependencies, so editors and players use the same rules.
abstract final class ArenaEngine {
  static const int maxProgramLength = 100;
  static const Set<String> supportedCommands = {
    'forward',
    'left',
    'right',
    'hello',
  };
  static const _dx = [0, 1, 0, -1];
  static const _dy = [-1, 0, 1, 0];

  /// Validate board data and prove that its finish can be reached using only
  /// the permitted commands within the program limit.
  static String? validateMission({
    required int size,
    required int startX,
    required int startY,
    required int direction,
    required int goalX,
    required int goalY,
    required Iterable<String> allowedBlocks,
  }) {
    final allowed = allowedBlocks.toSet();
    final error = _configurationError(
      size: size,
      startX: startX,
      startY: startY,
      direction: direction,
      goalX: goalX,
      goalY: goalY,
      allowed: allowed,
    );
    if (error != null) return error;
    if (_solve(
          size: size,
          startX: startX,
          startY: startY,
          direction: direction,
          goalX: goalX,
          goalY: goalY,
          allowed: allowed,
        ) ==
        null) {
      return 'Tujuan tidak dapat dicapai dengan blok yang diizinkan.';
    }
    return null;
  }

  /// Return the shortest valid solution, or null for invalid/unreachable data.
  /// Greetings are omitted because they cannot change the robot's state.
  static List<String>? solve({
    required int size,
    required int startX,
    required int startY,
    required int direction,
    required int goalX,
    required int goalY,
    required Iterable<String> allowedBlocks,
  }) {
    final allowed = allowedBlocks.toSet();
    if (_configurationError(
          size: size,
          startX: startX,
          startY: startY,
          direction: direction,
          goalX: goalX,
          goalY: goalY,
          allowed: allowed,
        ) !=
        null) {
      return null;
    }
    return _solve(
      size: size,
      startX: startX,
      startY: startY,
      direction: direction,
      goalX: goalX,
      goalY: goalY,
      allowed: allowed,
    );
  }

  /// Validate the entire program before executing any command. A board-edge
  /// collision stops execution at the last in-bounds cell. Reaching the finish
  /// succeeds only when the full program ends there without a collision.
  static ArenaRunResult run({
    required int size,
    required int startX,
    required int startY,
    required int direction,
    required int goalX,
    required int goalY,
    required Iterable<String> allowedBlocks,
    required Iterable<String> program,
  }) {
    final allowed = allowedBlocks.toSet();
    final commands = program.take(maxProgramLength + 1).toList();
    var error = _configurationError(
      size: size,
      startX: startX,
      startY: startY,
      direction: direction,
      goalX: goalX,
      goalY: goalY,
      allowed: allowed,
    );
    if (error == null) {
      if (commands.isEmpty) {
        error = 'Tambahkan minimal satu blok sebelum menjalankan program.';
      } else if (commands.length > maxProgramLength) {
        error = 'Program maksimal $maxProgramLength blok.';
      } else {
        for (final command in commands) {
          if (!supportedCommands.contains(command)) {
            error = 'Perintah "$command" tidak dikenal.';
            break;
          }
          if (!allowed.contains(command)) {
            error = 'Perintah "$command" tidak diizinkan dalam misi ini.';
            break;
          }
        }
      }
    }
    if (error != null) {
      return ArenaRunResult(
        x: startX,
        y: startY,
        direction: direction,
        reachedGoal: false,
        hitBoundary: false,
        error: error,
        steps: const [],
      );
    }

    var x = startX;
    var y = startY;
    var facing = direction;
    var hitBoundary = false;
    final steps = <ArenaStep>[];
    for (final command in commands) {
      switch (command) {
        case 'forward':
          final nextX = x + _dx[facing];
          final nextY = y + _dy[facing];
          if (!_inside(nextX, nextY, size)) {
            hitBoundary = true;
          } else {
            x = nextX;
            y = nextY;
          }
        case 'left':
          facing = (facing + 3) % 4;
        case 'right':
          facing = (facing + 1) % 4;
        case 'hello':
          break;
      }
      steps.add(
        ArenaStep(
          command: command,
          x: x,
          y: y,
          direction: facing,
          hitBoundary: hitBoundary,
        ),
      );
      if (hitBoundary) break;
    }
    return ArenaRunResult(
      x: x,
      y: y,
      direction: facing,
      reachedGoal: !hitBoundary && x == goalX && y == goalY,
      hitBoundary: hitBoundary,
      error: hitBoundary ? 'Robot menabrak batas papan.' : null,
      steps: steps,
    );
  }

  static bool _inside(int x, int y, int size) =>
      x >= 0 && y >= 0 && x < size && y < size;

  static String? _configurationError({
    required int size,
    required int startX,
    required int startY,
    required int direction,
    required int goalX,
    required int goalY,
    required Set<String> allowed,
  }) {
    if (size < 3 || size > 12) return 'Ukuran papan harus 3 sampai 12.';
    if (!_inside(startX, startY, size)) {
      return 'Posisi awal harus berada di dalam papan.';
    }
    if (!_inside(goalX, goalY, size)) {
      return 'Posisi tujuan harus berada di dalam papan.';
    }
    if (direction < 0 || direction > 3) {
      return 'Arah awal harus bernilai 0 sampai 3.';
    }
    if (startX == goalX && startY == goalY) {
      return 'Posisi awal dan tujuan harus berbeda.';
    }
    if (allowed.isEmpty) return 'Pilih minimal satu blok yang diizinkan.';
    if (allowed.any((command) => !supportedCommands.contains(command))) {
      return 'Daftar blok berisi perintah yang tidak dikenal.';
    }
    return null;
  }

  static List<String>? _solve({
    required int size,
    required int startX,
    required int startY,
    required int direction,
    required int goalX,
    required int goalY,
    required Set<String> allowed,
  }) {
    int stateId(int x, int y, int facing) => (y * size + x) * 4 + facing;
    final startId = stateId(startX, startY, direction);
    final visited = <int>{startId};
    final previous = <int, ({int state, String command})>{};
    final queue = [(x: startX, y: startY, direction: direction, depth: 0)];
    var head = 0;
    while (head < queue.length) {
      final current = queue[head++];
      final currentId = stateId(current.x, current.y, current.direction);
      if (current.x == goalX && current.y == goalY) {
        final solution = <String>[];
        var cursor = currentId;
        while (cursor != startId) {
          final step = previous[cursor]!;
          solution.add(step.command);
          cursor = step.state;
        }
        return List.unmodifiable(solution.reversed);
      }
      if (current.depth == maxProgramLength) continue;
      for (final command in const ['forward', 'left', 'right']) {
        if (!allowed.contains(command)) continue;
        var x = current.x;
        var y = current.y;
        var facing = current.direction;
        switch (command) {
          case 'forward':
            x += _dx[facing];
            y += _dy[facing];
            if (!_inside(x, y, size)) continue;
          case 'left':
            facing = (facing + 3) % 4;
          case 'right':
            facing = (facing + 1) % 4;
        }
        final nextId = stateId(x, y, facing);
        if (!visited.add(nextId)) continue;
        previous[nextId] = (state: currentId, command: command);
        queue.add((x: x, y: y, direction: facing, depth: current.depth + 1));
      }
    }
    return null;
  }
}
