import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/arena_engine.dart';
import '../../domain/programming_engine.dart';
import '../../domain/programming_program.dart';

class ArenaMission {
  const ArenaMission({
    required this.id,
    required this.title,
    required this.description,
    required this.level,
    required this.size,
    required this.startX,
    required this.startY,
    required this.direction,
    required this.goalX,
    required this.goalY,
    required this.allowedBlocks,
    required this.xp,
    required this.published,
    this.boardHeight,
    this.obstacles = const [],
    this.collectibles = const [],
    this.maxBlocks = 100,
    this.maxInstructions = 1000,
    this.maxLoopIterations = 100,
    this.maxNestingDepth = 6,
    this.stepDelayMs = 360,
    this.requiredBlocks = const [],
    this.curriculumOrder,
  });

  final String id;
  final String title;
  final String description;

  final int level;
  final int size;

  final int startX;
  final int startY;
  final int direction;

  final int goalX;
  final int goalY;

  final List<String> allowedBlocks;

  final int xp;
  final bool published;

  final int? boardHeight;
  final int? curriculumOrder;

  final List<GridPoint> obstacles;
  final List<GridPoint> collectibles;

  final int maxBlocks;
  final int maxInstructions;
  final int maxLoopIterations;
  final int maxNestingDepth;
  final int stepDelayMs;

  final List<String> requiredBlocks;

  int get height => boardHeight ?? size;

  ProgrammingBoard get board {
    return ProgrammingBoard(
      width: size,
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
      stepDelayMs: stepDelayMs,
    );
  }

  ProgrammingBoard toProgrammingBoard() {
    return board;
  }

  /// Membuat salinan mission tanpa kehilangan konfigurasi existing.
  ///
  /// Ini sangat berguna untuk Admin Editor.
  ArenaMission copyWith({
    String? id,
    String? title,
    String? description,
    int? level,
    int? size,
    int? startX,
    int? startY,
    int? direction,
    int? goalX,
    int? goalY,
    List<String>? allowedBlocks,
    int? xp,
    bool? published,
    int? boardHeight,
    List<GridPoint>? obstacles,
    List<GridPoint>? collectibles,
    int? maxBlocks,
    int? maxInstructions,
    int? maxLoopIterations,
    int? maxNestingDepth,
    int? stepDelayMs,
    List<String>? requiredBlocks,
    int? curriculumOrder,
  }) {
    return ArenaMission(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      level: level ?? this.level,
      size: size ?? this.size,
      startX: startX ?? this.startX,
      startY: startY ?? this.startY,
      direction: direction ?? this.direction,
      goalX: goalX ?? this.goalX,
      goalY: goalY ?? this.goalY,
      allowedBlocks: allowedBlocks ?? this.allowedBlocks,
      xp: xp ?? this.xp,
      published: published ?? this.published,
      boardHeight: boardHeight ?? this.boardHeight,
      obstacles: obstacles ?? this.obstacles,
      collectibles: collectibles ?? this.collectibles,
      maxBlocks: maxBlocks ?? this.maxBlocks,
      maxInstructions: maxInstructions ?? this.maxInstructions,
      maxLoopIterations: maxLoopIterations ?? this.maxLoopIterations,
      maxNestingDepth: maxNestingDepth ?? this.maxNestingDepth,
      stepDelayMs: stepDelayMs ?? this.stepDelayMs,
      requiredBlocks: requiredBlocks ?? this.requiredBlocks,
      curriculumOrder: curriculumOrder ?? this.curriculumOrder,
    );
  }

  factory ArenaMission.fromMap(Map<String, dynamic> map) {
    final config = map['programming_config'] is Map
        ? Map<String, dynamic>.from(map['programming_config'] as Map)
        : <String, dynamic>{};

    final schemaVersion = (config['schema_version'] as num?)?.toInt();

    if (schemaVersion != null && schemaVersion != 1) {
      throw const FormatException(
        'Versi konfigurasi Programming Lab belum didukung.',
      );
    }

    List<GridPoint> parsePoints(String key) {
      final raw = config[key] as List? ?? const [];

      final result = <GridPoint>[];

      for (final item in raw) {
        if (item is! Map) {
          continue;
        }

        final point = Map<String, dynamic>.from(item);

        final x = point['x'];
        final y = point['y'];

        if (x is! num || y is! num) {
          continue;
        }

        result.add(GridPoint(x: x.toInt(), y: y.toInt()));
      }

      return result;
    }

    List<String> parseStringList(dynamic value) {
      if (value is! List) {
        return [];
      }

      return value.map((item) => item.toString()).toList();
    }

    final allowedBlocks = parseStringList(map['allowed_blocks']);

    return ArenaMission(
      id: map['id'].toString(),
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      level: (map['level_number'] as num).toInt(),
      size: (map['board_size'] as num).toInt(),
      startX: (map['start_x'] as num).toInt(),
      startY: (map['start_y'] as num).toInt(),
      direction: (map['start_direction'] as num).toInt(),
      goalX: (map['goal_x'] as num).toInt(),
      goalY: (map['goal_y'] as num).toInt(),
      allowedBlocks: allowedBlocks,
      xp: (map['xp_reward'] as num).toInt(),
      published: map['is_published'] == true,
      boardHeight: (config['height'] as num?)?.toInt(),
      obstacles: parsePoints('obstacles'),
      collectibles: parsePoints('collectibles'),
      maxBlocks: (config['max_blocks'] as num?)?.toInt() ?? 100,
      maxInstructions: (config['max_instructions'] as num?)?.toInt() ?? 1000,
      maxLoopIterations:
          (config['max_loop_iterations'] as num?)?.toInt() ?? 100,
      maxNestingDepth: (config['max_nesting_depth'] as num?)?.toInt() ?? 6,
      stepDelayMs: (config['step_delay_ms'] as num?)?.toInt() ?? 360,
      requiredBlocks: parseStringList(config['required_blocks']),
      curriculumOrder: (config['curriculum_order'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toProgrammingConfig() {
    return {
      'schema_version': 1,

      // Board
      'height': height,

      // Board objects
      'obstacles': [
        for (final point in obstacles) {'x': point.x, 'y': point.y},
      ],

      'collectibles': [
        for (final point in collectibles) {'x': point.x, 'y': point.y},
      ],

      // Programming limits
      'max_blocks': maxBlocks,
      'max_instructions': maxInstructions,
      'max_loop_iterations': maxLoopIterations,
      'max_nesting_depth': maxNestingDepth,
      'step_delay_ms': stepDelayMs,

      // Mission rule
      'required_blocks': requiredBlocks,

      if (curriculumOrder != null) 'curriculum_order': curriculumOrder,
    };
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title.trim(),
      'description': description.trim(),

      'level_number': level,

      'board_size': size,

      'start_x': startX,
      'start_y': startY,
      'start_direction': direction,

      'goal_x': goalX,
      'goal_y': goalY,

      'allowed_blocks': allowedBlocks,

      'xp_reward': xp,

      'is_published': published,

      'programming_config': toProgrammingConfig(),
    };
  }

  String? get validationError {
    final cleanedTitle = title.trim();

    final cleanedDescription = description.trim();

    if (cleanedTitle.length < 3 || cleanedTitle.length > 120) {
      return 'Judul misi harus berisi 3–120 karakter.';
    }

    if (cleanedDescription.length > 2000) {
      return 'Deskripsi maksimal 2000 karakter.';
    }

    if (level < 1 || level > 9999) {
      return 'Nomor level harus antara 1–9999.';
    }

    if (xp < 0 || xp > 1000) {
      return 'Hadiah XP harus antara 0–1000.';
    }

    if (size < 3 || size > 12 || height < 3 || height > 12) {
      return 'Ukuran papan harus 3 sampai 12.';
    }

    if (direction < 0 || direction > 3) {
      return 'Arah awal karakter tidak valid.';
    }

    if (startX < 0 || startX >= size || startY < 0 || startY >= height) {
      return 'Posisi awal karakter berada di luar papan.';
    }

    if (goalX < 0 || goalX >= size || goalY < 0 || goalY >= height) {
      return 'Posisi tujuan berada di luar papan.';
    }

    if (startX == goalX && startY == goalY) {
      return 'Posisi awal dan tujuan harus berbeda.';
    }

    if (allowedBlocks.isEmpty) {
      return 'Minimal satu blok harus tersedia.';
    }

    if (allowedBlocks.length != allowedBlocks.toSet().length) {
      return 'Blok yang diizinkan tidak boleh duplikat.';
    }

    if (requiredBlocks.length != requiredBlocks.toSet().length) {
      return 'Blok wajib tidak boleh duplikat.';
    }

    for (final required in requiredBlocks) {
      if (!allowedBlocks.contains(required)) {
        return 'Blok wajib "$required" harus tersedia pada daftar blok yang diizinkan.';
      }
    }

    if (maxBlocks < 1 || maxBlocks > 100) {
      return 'Maksimal blok harus antara 1–100.';
    }

    if (maxInstructions < 1 || maxInstructions > 2000) {
      return 'Maksimal instruksi harus antara 1–2000.';
    }

    if (maxLoopIterations < 1 || maxLoopIterations > 200) {
      return 'Maksimal loop harus antara 1–200.';
    }

    if (maxNestingDepth < 1 || maxNestingDepth > 8) {
      return 'Kedalaman logika harus antara 1–8.';
    }

    if (stepDelayMs < 80 || stepDelayMs > 1000) {
      return 'Kecepatan animasi harus antara 80–1000 ms.';
    }

    if (curriculumOrder != null &&
        (curriculumOrder! < 1 || curriculumOrder! > 9999)) {
      return 'Nomor kurikulum harus 1–9999.';
    }

    final obstacleKeys = <String>{};

    for (final point in obstacles) {
      if (!_pointInsideBoard(point)) {
        return 'Ada penghalang yang berada di luar papan.';
      }

      final key = '${point.x},${point.y}';

      if (!obstacleKeys.add(key)) {
        return 'Penghalang tidak boleh duplikat.';
      }

      if (point.x == startX && point.y == startY) {
        return 'Penghalang tidak boleh menutupi posisi awal.';
      }

      if (point.x == goalX && point.y == goalY) {
        return 'Penghalang tidak boleh menutupi tujuan.';
      }
    }

    final collectibleKeys = <String>{};

    for (final point in collectibles) {
      if (!_pointInsideBoard(point)) {
        return 'Ada collectible yang berada di luar papan.';
      }

      final key = '${point.x},${point.y}';

      if (!collectibleKeys.add(key)) {
        return 'Collectible tidak boleh duplikat.';
      }

      if (obstacleKeys.contains(key)) {
        return 'Collectible tidak boleh berada di atas penghalang.';
      }
    }

    if (collectibles.length > 12) {
      return 'Maksimal 12 collectible dalam satu mission.';
    }

    return ProgrammingEngine.validateMission(board);
  }

  bool _pointInsideBoard(GridPoint point) {
    return point.x >= 0 && point.y >= 0 && point.x < size && point.y < height;
  }
}

class ArenaPlayerProgress {
  const ArenaPlayerProgress({
    required this.userId,
    required this.missionId,
    required this.completedAt,
    required this.bestBlockCount,
    required this.xpAwarded,
    this.playerName = '',
    this.missionTitle = '',
    this.solutionProgram = const [],
  });

  final String userId;
  final String missionId;

  final String playerName;
  final String missionTitle;

  final DateTime completedAt;

  final int bestBlockCount;
  final int xpAwarded;

  final List<ProgrammingBlock> solutionProgram;

  factory ArenaPlayerProgress.fromMap(Map<String, dynamic> map) {
    final mission = map['arena_missions'];

    return ArenaPlayerProgress(
      userId: map['user_id'].toString(),
      missionId: map['mission_id'].toString(),
      completedAt: DateTime.parse(map['completed_at'].toString()),

      // Progress lama mungkin belum menyimpan
      // jumlah blok terbaik.
      bestBlockCount: (map['best_block_count'] as num?)?.toInt() ?? 0,

      xpAwarded: (map['xp_awarded'] as num).toInt(),

      solutionProgram: (map['solution_program'] as List? ?? const [])
          .map(ProgrammingBlock.fromJson)
          .toList(),

      playerName: map['player_name']?.toString() ?? '',

      missionTitle:
          map['mission_title']?.toString() ??
          (mission is Map ? mission['title']?.toString() : null) ??
          '',
    );
  }
}

class ArenaRepository {
  ArenaRepository(this.client);

  final SupabaseClient client;

  String get userId {
    final currentUser = client.auth.currentUser;

    if (currentUser == null) {
      throw StateError('Harus login');
    }

    return currentUser.id;
  }

  Future<List<ArenaMission>> missions({bool admin = false}) async {
    final missions = <String, ArenaMission>{};

    const pageSize = 500;

    for (var offset = 0; ; offset += pageSize) {
      final query = client.from('arena_missions').select();

      final rows = await (admin ? query : query.eq('is_published', true))
          .order('level_number')
          .order('id')
          .range(offset, offset + pageSize - 1);

      for (final row in rows) {
        final mission = ArenaMission.fromMap(Map<String, dynamic>.from(row));

        missions[mission.id] = mission;
      }

      if (rows.length < pageSize) {
        return missions.values.toList();
      }
    }
  }

  Future<Set<String>> completedIds() async {
    final rows = await progress();

    return rows.map((row) => row.missionId).toSet();
  }

  Future<List<ArenaPlayerProgress>> progress() async {
    final result = <(String, String), ArenaPlayerProgress>{};

    const pageSize = 500;

    for (var offset = 0; ; offset += pageSize) {
      final rows = await client
          .from('arena_progress')
          .select('*, arena_missions(title)')
          .eq('user_id', userId)
          .order('completed_at', ascending: false)
          .order('mission_id')
          .range(offset, offset + pageSize - 1);

      for (final row in rows) {
        final progress = ArenaPlayerProgress.fromMap(
          Map<String, dynamic>.from(row),
        );

        result[(progress.userId, progress.missionId)] = progress;
      }

      if (rows.length < pageSize) {
        return result.values.toList();
      }
    }
  }

  Future<List<ArenaPlayerProgress>> adminProgress() async {
    final result = <(String, String), ArenaPlayerProgress>{};

    const pageSize = 500;

    for (var offset = 0; ; offset += pageSize) {
      final response = await client.rpc(
        'arena_admin_progress',
        params: {'p_offset': offset, 'p_limit': pageSize},
      );

      final rows = response as List;

      for (final row in rows) {
        final progress = ArenaPlayerProgress.fromMap(
          Map<String, dynamic>.from(row as Map),
        );

        result[(progress.userId, progress.missionId)] = progress;
      }

      if (rows.length < pageSize) {
        return result.values.toList();
      }
    }
  }

  /// Submit format legacy.
  ///
  /// Digunakan hanya untuk mission yang memakai blok
  /// primitive lama.
  Future<Map<String, dynamic>> submit(
    String missionId,
    List<String> blocks,
  ) async {
    if (blocks.isEmpty || blocks.length > ArenaEngine.maxProgramLength) {
      throw ArgumentError('Program harus berisi 1–100 blok.');
    }

    const legacyBlocks = {'forward', 'left', 'right', 'hello'};

    if (blocks.any((block) => !legacyBlocks.contains(block))) {
      throw ArgumentError('Program legacy berisi perintah yang tidak dikenal.');
    }

    final result = await client.rpc(
      'arena_submit_mission',
      params: {'p_mission_id': missionId, 'p_blocks': blocks},
    );

    return Map<String, dynamic>.from(result as Map);
  }

  Future<Map<String, dynamic>> submitProgram(
    String missionId,
    List<ProgrammingBlock> program,
  ) async {
    if (program.isEmpty) {
      throw ArgumentError('Program tidak boleh kosong.');
    }

    final blockCount = program.fold<int>(
      0,
      (total, block) => total + block.blockCount,
    );

    if (blockCount > 100) {
      throw ArgumentError('Program harus berisi maksimal 100 blok.');
    }

    const legacyBlocks = {'forward', 'left', 'right', 'hello'};

    final canUseLegacySubmit = program.every(
      (block) =>
          legacyBlocks.contains(block.type) &&
          block.body.isEmpty &&
          block.elseBody.isEmpty,
    );

    if (canUseLegacySubmit) {
      return submit(missionId, program.map((block) => block.type).toList());
    }

    final result = await client.rpc(
      'arena_submit_program',
      params: {
        'p_mission_id': missionId,
        'p_program': program.map((block) => block.toJson()).toList(),
      },
    );

    return Map<String, dynamic>.from(result as Map);
  }

  Future<String> character() async {
    final row = await client
        .from('arena_player_preferences')
        .select('character_id')
        .eq('user_id', userId)
        .maybeSingle();

    return row?['character_id']?.toString() ?? 'robot';
  }

  Future<void> selectCharacter(String id) async {
    const availableCharacters = {'robot', 'fox', 'owl', 'cat'};

    if (!availableCharacters.contains(id)) {
      throw ArgumentError('Karakter tidak tersedia.');
    }

    await client.from('arena_player_preferences').upsert({
      'user_id': userId,
      'character_id': id,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> saveMission(
    ArenaMission mission, {
    bool creating = false,
  }) async {
    final validationError = mission.validationError;

    if (validationError != null) {
      throw ArgumentError(validationError);
    }

    if (!creating && mission.id.isEmpty) {
      throw ArgumentError('ID misi wajib diisi.');
    }

    final payload = mission.toMap();

    if (creating) {
      await client.from('arena_missions').insert(payload);

      return;
    }

    await client
        .from('arena_missions')
        .update({
          ...payload,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', mission.id)
        .select('id')
        .single();
  }

  Future<void> deleteMission(String id) async {
    if (id.trim().isEmpty) {
      throw ArgumentError('ID misi tidak valid.');
    }

    await client
        .from('arena_missions')
        .delete()
        .eq('id', id)
        .select('id')
        .single();
  }

  Future<void> setPublished(String missionId, bool published) async {
    if (missionId.trim().isEmpty) {
      throw ArgumentError('ID misi tidak valid.');
    }

    await client
        .from('arena_missions')
        .update({
          'is_published': published,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', missionId)
        .select('id')
        .single();
  }
}
