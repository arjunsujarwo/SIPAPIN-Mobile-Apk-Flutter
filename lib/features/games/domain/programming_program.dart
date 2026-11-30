/// Immutable syntax dan konfigurasi papan untuk Programming Lab.
///
/// File ini tidak bergantung pada Flutter sehingga model program dapat
/// digunakan oleh:
/// - editor blok;
/// - interpreter;
/// - Supabase;
/// - code preview Python/Dart/PHP.
class GridPoint {
  const GridPoint({required this.x, required this.y});

  final int x;
  final int y;

  factory GridPoint.fromJson(Map<String, dynamic> json) {
    return GridPoint(
      x: (json['x'] as num).toInt(),
      y: (json['y'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() => {'x': x, 'y': y};

  @override
  bool operator ==(Object other) =>
      other is GridPoint && x == other.x && y == other.y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => '($x, $y)';
}

class ProgrammingBlock {
  ProgrammingBlock({
    required this.type,
    this.id,
    this.count = 2,
    this.condition = 'path_ahead',
    List<ProgrammingBlock> body = const [],
    List<ProgrammingBlock> elseBody = const [],
  }) : body = List.unmodifiable(body),
       elseBody = List.unmodifiable(elseBody);

  /// Seluruh block yang dikenali Programming Lab.
  ///
  /// Sengaja tidak meniru semua Scratch secara mentah.
  /// Hanya block yang masuk akal dalam grid programming game.
  static const types = <String>{
    // Motion
    'forward',
    'backward',
    'left',
    'right',
    'turn_around',

    // Looks
    'hello',

    // Control
    'repeat',
    'repeat_until',
    'if',
    'if_else',
    'while',
  };

  static const conditions = <String>{
    'path_ahead',
    'path_left',
    'path_right',
    'goal_reached',
    'item_here',
    'items_remaining',
  };

  /// Urutan block default.
  ///
  /// Ini berguna untuk misi baru yang tidak mempunyai konfigurasi
  /// allowed_blocks khusus.
  static const defaultBlocks = <String>[
    'forward',
    'backward',
    'left',
    'right',
    'turn_around',
    'hello',
    'repeat',
    'repeat_until',
    'if',
    'if_else',
    'while',
  ];

  final String type;
  final String? id;

  /// Digunakan oleh repeat.
  final int count;

  /// Digunakan block bersyarat.
  final String condition;

  final List<ProgrammingBlock> body;
  final List<ProgrammingBlock> elseBody;

  int get blockCount {
    return 1 +
        body.fold<int>(0, (total, child) => total + child.blockCount) +
        elseBody.fold<int>(0, (total, child) => total + child.blockCount);
  }

  bool get isControl {
    return const {
      'repeat',
      'repeat_until',
      'if',
      'if_else',
      'while',
    }.contains(type);
  }

  bool get usesCondition {
    return const {'repeat_until', 'if', 'if_else', 'while'}.contains(type);
  }

  bool get usesCount => type == 'repeat';

  factory ProgrammingBlock.fromJson(dynamic value) {
    // Support format lama.
    if (value is String) {
      return ProgrammingBlock(type: value);
    }

    if (value is! Map || value['type'] is! String) {
      throw const FormatException('Format blok program tidak valid.');
    }

    List<ProgrammingBlock> children(String key) {
      final raw = value[key];

      if (raw == null) {
        return const [];
      }

      if (raw is! List) {
        throw FormatException('Isi $key harus berupa daftar blok.');
      }

      return raw.map(ProgrammingBlock.fromJson).toList();
    }

    final count = value['count'];

    if (count != null && count is! int) {
      throw const FormatException('Jumlah pengulangan harus bilangan bulat.');
    }

    if (value['id'] != null && value['id'] is! String ||
        value['condition'] != null && value['condition'] is! String) {
      throw const FormatException('Identitas atau kondisi blok tidak valid.');
    }

    return ProgrammingBlock(
      type: value['type'] as String,
      id: value['id'] as String?,
      count: count as int? ?? 2,
      condition: value['condition'] as String? ?? 'path_ahead',
      body: children('body'),
      elseBody: children('else_body'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'type': type,
      if (id != null) 'id': id,
      if (usesCount) 'count': count,
      if (usesCondition) 'condition': condition,
      if (isControl) 'body': body.map((block) => block.toJson()).toList(),
      if (type == 'if_else')
        'else_body': elseBody.map((block) => block.toJson()).toList(),
    };
  }

  ProgrammingBlock copyWith({
    String? type,
    String? id,
    int? count,
    String? condition,
    List<ProgrammingBlock>? body,
    List<ProgrammingBlock>? elseBody,
  }) {
    return ProgrammingBlock(
      type: type ?? this.type,
      id: id ?? this.id,
      count: count ?? this.count,
      condition: condition ?? this.condition,
      body: body ?? this.body,
      elseBody: elseBody ?? this.elseBody,
    );
  }
}

class ProgrammingBoard {
  ProgrammingBoard({
    required this.width,
    required this.height,
    required this.startX,
    required this.startY,
    required this.direction,
    required this.goalX,
    required this.goalY,
    List<GridPoint> obstacles = const [],
    List<GridPoint> collectibles = const [],
    List<String> allowedBlocks = ProgrammingBlock.defaultBlocks,
    List<String> requiredBlocks = const [],
    this.maxBlocks = 100,
    this.maxInstructions = 1000,
    this.maxLoopIterations = 100,
    this.maxNestingDepth = 6,
    this.stepDelayMs = 360,
  }) : obstacles = List.unmodifiable(obstacles),
       collectibles = List.unmodifiable(collectibles),
       allowedBlocks = List.unmodifiable(allowedBlocks),
       requiredBlocks = List.unmodifiable(requiredBlocks);

  final int width;
  final int height;

  final int startX;
  final int startY;

  /// 0 utara
  /// 1 timur
  /// 2 selatan
  /// 3 barat
  final int direction;

  final int goalX;
  final int goalY;

  final List<GridPoint> obstacles;
  final List<GridPoint> collectibles;

  final List<String> allowedBlocks;
  final List<String> requiredBlocks;

  final int maxBlocks;
  final int maxInstructions;
  final int maxLoopIterations;
  final int maxNestingDepth;
  final int stepDelayMs;

  bool contains(int x, int y) {
    return x >= 0 && y >= 0 && x < width && y < height;
  }

  factory ProgrammingBoard.fromConfig(Map<String, dynamic> json) {
    int integer(String key, int fallback) {
      return (json[key] as num?)?.toInt() ?? fallback;
    }

    List<GridPoint> points(String key) {
      return (json[key] as List? ?? const []).map((point) {
        if (point is List && point.length == 2) {
          return GridPoint(
            x: (point[0] as num).toInt(),
            y: (point[1] as num).toInt(),
          );
        }

        return GridPoint.fromJson(Map<String, dynamic>.from(point as Map));
      }).toList();
    }

    final size = integer('board_size', 5);

    return ProgrammingBoard(
      width: integer('width', size),
      height: integer('height', size),
      startX: integer('start_x', 0),
      startY: integer('start_y', 0),
      direction: integer('start_direction', integer('direction', 1)),
      goalX: integer('goal_x', size - 1),
      goalY: integer('goal_y', size - 1),
      obstacles: points('obstacles'),
      collectibles: points('collectibles'),
      allowedBlocks:
          (json['allowed_blocks'] as List?)?.cast<String>() ??
          ProgrammingBlock.defaultBlocks,
      requiredBlocks:
          (json['required_blocks'] as List?)?.cast<String>() ?? const [],
      maxBlocks: integer('max_blocks', 100),
      maxInstructions: integer('max_instructions', 1000),
      maxLoopIterations: integer('max_loop_iterations', 100),
      maxNestingDepth: integer('max_nesting_depth', 6),
      stepDelayMs: integer('step_delay_ms', 360),
    );
  }

  Map<String, dynamic> toConfig() {
    return {
      'board_size': width,
      'width': width,
      'height': height,
      'start_x': startX,
      'start_y': startY,
      'start_direction': direction,
      'goal_x': goalX,
      'goal_y': goalY,
      'obstacles': obstacles.map((point) => point.toJson()).toList(),
      'collectibles': collectibles.map((point) => point.toJson()).toList(),
      'allowed_blocks': allowedBlocks,
      'required_blocks': requiredBlocks,
      'max_blocks': maxBlocks,
      'max_instructions': maxInstructions,
      'max_loop_iterations': maxLoopIterations,
      'max_nesting_depth': maxNestingDepth,
      'step_delay_ms': stepDelayMs,
    };
  }

  String? get configurationError {
    if (width < 1 || width > 12 || height < 1 || height > 12) {
      return 'Ukuran papan harus antara 1 dan 12 petak.';
    }

    if (!contains(startX, startY) || !contains(goalX, goalY)) {
      return 'Posisi awal dan tujuan harus berada di dalam papan.';
    }

    if (direction < 0 || direction > 3) {
      return 'Arah awal tidak valid.';
    }

    if (maxBlocks < 1 ||
        maxBlocks > 100 ||
        maxInstructions < 1 ||
        maxInstructions > 2000 ||
        maxLoopIterations < 1 ||
        maxLoopIterations > 200 ||
        maxNestingDepth < 1 ||
        maxNestingDepth > 8 ||
        stepDelayMs < 80 ||
        stepDelayMs > 1000) {
      return 'Batas program atau kecepatan animasi tidak valid.';
    }

    if (allowedBlocks.isEmpty ||
        allowedBlocks.toSet().length != allowedBlocks.length ||
        !allowedBlocks.every(ProgrammingBlock.types.contains) ||
        !requiredBlocks.every(allowedBlocks.contains) ||
        requiredBlocks.toSet().length != requiredBlocks.length) {
      return 'Daftar blok yang diizinkan atau diwajibkan tidak valid.';
    }

    if (collectibles.length > 12) {
      return 'Misi mendukung maksimal 12 benda koleksi.';
    }

    if (obstacles.toSet().length != obstacles.length ||
        collectibles.toSet().length != collectibles.length ||
        [
          ...obstacles,
          ...collectibles,
        ].any((point) => !contains(point.x, point.y))) {
      return 'Rintangan dan koleksi harus unik dan berada di dalam papan.';
    }

    if (obstacles.contains(GridPoint(x: startX, y: startY)) ||
        obstacles.contains(GridPoint(x: goalX, y: goalY)) ||
        collectibles.any(obstacles.contains)) {
      return 'Rintangan tidak boleh menutupi awal, tujuan, atau koleksi.';
    }

    return null;
  }
}

/// Generator source-code dari block program.
///
/// Code preview hanya representasi pendidikan.
/// Kode tidak dieksekusi oleh Flutter.
abstract final class ProgrammingCodeGenerator {
  static String generate(List<ProgrammingBlock> program, String language) {
    final lang = language.toLowerCase();

    if (!const {'python', 'dart', 'php'}.contains(lang)) {
      throw ArgumentError.value(language, 'language', 'Bahasa tidak didukung');
    }

    final lines = <String>[];

    var loopId = 0;

    final python = lang == 'python';

    final php = lang == 'php';

    final receiver = php ? r'$robot->' : 'robot.';

    const commandNames = <String, Map<String, String>>{
      'python': {
        'forward': 'move_forward',
        'backward': 'move_backward',
        'left': 'turn_left',
        'right': 'turn_right',
        'turn_around': 'turn_around',
        'hello': 'say_hello',
      },
      'dart': {
        'forward': 'moveForward',
        'backward': 'moveBackward',
        'left': 'turnLeft',
        'right': 'turnRight',
        'turn_around': 'turnAround',
        'hello': 'sayHello',
      },
      'php': {
        'forward': 'moveForward',
        'backward': 'moveBackward',
        'left': 'turnLeft',
        'right': 'turnRight',
        'turn_around': 'turnAround',
        'hello': 'sayHello',
      },
    };

    const predicateNames = <String, Map<String, String>>{
      'python': {
        'path_ahead': 'path_ahead',
        'path_left': 'path_left',
        'path_right': 'path_right',
        'goal_reached': 'goal_reached',
        'item_here': 'item_here',
        'items_remaining': 'items_remaining',
      },
      'dart': {
        'path_ahead': 'pathAhead',
        'path_left': 'pathLeft',
        'path_right': 'pathRight',
        'goal_reached': 'goalReached',
        'item_here': 'itemHere',
        'items_remaining': 'itemsRemaining',
      },
      'php': {
        'path_ahead': 'pathAhead',
        'path_left': 'pathLeft',
        'path_right': 'pathRight',
        'goal_reached': 'goalReached',
        'item_here': 'itemHere',
        'items_remaining': 'itemsRemaining',
      },
    };

    final commands = commandNames[lang]!;

    final predicates = predicateNames[lang]!;

    void emit(int depth, String text) {
      lines.add('${'  ' * depth}$text');
    }

    String condition(ProgrammingBlock block) {
      final predicate = predicates[block.condition];

      if (predicate == null) {
        throw ArgumentError('Kondisi ${block.condition} tidak dikenal.');
      }

      return '$receiver$predicate()';
    }

    void render(List<ProgrammingBlock> blocks, int depth) {
      if (blocks.isEmpty && python) {
        emit(depth, 'pass');
      }

      for (final block in blocks) {
        if (!ProgrammingBlock.types.contains(block.type)) {
          throw ArgumentError('Blok ${block.type} tidak dikenal.');
        }

        if (!block.isControl) {
          final command = commands[block.type];

          if (command == null) {
            throw ArgumentError(
              'Blok ${block.type} tidak mempunyai generator kode.',
            );
          }

          emit(
            depth,
            '$receiver$command()'
            '${python ? '' : ';'}',
          );

          continue;
        }

        switch (block.type) {
          case 'repeat':
            final iterator = 'i${loopId++}';

            if (python) {
              emit(depth, 'for $iterator in range(${block.count}):');
            } else if (php) {
              emit(
                depth,
                'for ('
                '\$$iterator = 0; '
                '\$$iterator < ${block.count}; '
                '\$$iterator++'
                ') {',
              );
            } else {
              emit(
                depth,
                'for (var $iterator = 0; '
                '$iterator < ${block.count}; '
                '$iterator++) {',
              );
            }

            render(block.body, depth + 1);

            if (!python) {
              emit(depth, '}');
            }

            break;

          case 'repeat_until':
            final predicate = condition(block);

            final untilCondition = python ? 'not $predicate' : '!$predicate';

            emit(
              depth,
              python ? 'while $untilCondition:' : 'while ($untilCondition) {',
            );

            render(block.body, depth + 1);

            if (!python) {
              emit(depth, '}');
            }

            break;

          case 'if':
            final predicate = condition(block);

            emit(depth, python ? 'if $predicate:' : 'if ($predicate) {');

            render(block.body, depth + 1);

            if (!python) {
              emit(depth, '}');
            }

            break;

          case 'if_else':
            final predicate = condition(block);

            emit(depth, python ? 'if $predicate:' : 'if ($predicate) {');

            render(block.body, depth + 1);

            emit(depth, python ? 'else:' : '} else {');

            render(block.elseBody, depth + 1);

            if (!python) {
              emit(depth, '}');
            }

            break;

          case 'while':
            final predicate = condition(block);

            emit(depth, python ? 'while $predicate:' : 'while ($predicate) {');

            render(block.body, depth + 1);

            if (!python) {
              emit(depth, '}');
            }

            break;
        }
      }
    }

    if (php) {
      lines.add('<?php');
    }

    lines.add(
      '${python ? '#' : '//'} '
      'SIPAPIN Programming Lab',
    );

    lines.add(
      '${python ? '#' : '//'} '
      'Gerakan robot mengambil permata otomatis.',
    );

    if (lang == 'dart') {
      lines.add('void main() {');

      render(program, 1);

      lines.add('}');
    } else {
      render(program, 0);
    }

    return lines.join('\n');
  }
}
