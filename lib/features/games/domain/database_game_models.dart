class DatabaseTable {
  const DatabaseTable({
    required this.name,
    required this.columns,
    required this.rows,
  });

  final String name;
  final List<String> columns;
  final List<Map<String, Object?>> rows;

  factory DatabaseTable.fromMap(Map<String, dynamic> map) {
    final columns = (map['columns'] as List? ?? const [])
        .map((item) => item.toString())
        .toList();

    final rows = <Map<String, Object?>>[];

    for (final rawRow in (map['rows'] as List? ?? const [])) {
      if (rawRow is Map) {
        rows.add(
          rawRow.map<String, Object?>(
            (key, value) => MapEntry(key.toString(), value),
          ),
        );
      }
    }

    return DatabaseTable(
      name: map['name']?.toString() ?? '',
      columns: columns,
      rows: rows,
    );
  }
}

class DatabaseExpectedResult {
  const DatabaseExpectedResult({
    required this.columns,
    required this.rows,
    required this.orderMatters,
  });

  final List<String> columns;
  final List<Map<String, Object?>> rows;
  final bool orderMatters;

  factory DatabaseExpectedResult.fromMap(Map<String, dynamic> map) {
    final columns = (map['columns'] as List? ?? const [])
        .map((item) => item.toString())
        .toList();

    final rows = <Map<String, Object?>>[];

    for (final rawRow in (map['rows'] as List? ?? const [])) {
      if (rawRow is Map) {
        rows.add(
          rawRow.map<String, Object?>(
            (key, value) => MapEntry(key.toString(), value),
          ),
        );
      }
    }

    return DatabaseExpectedResult(
      columns: columns,
      rows: rows,
      orderMatters: map['order_matters'] == true,
    );
  }
}

class DatabaseMission {
  const DatabaseMission({
    required this.id,
    required this.title,
    required this.description,
    required this.objective,
    required this.difficulty,
    required this.curriculumOrder,
    required this.xpReward,
    required this.tables,
    required this.expectedResult,
    required this.allowedConcepts,
    required this.hints,
  });

  final String id;
  final String title;
  final String description;
  final String objective;
  final String difficulty;
  final int curriculumOrder;
  final int xpReward;
  final List<DatabaseTable> tables;
  final DatabaseExpectedResult expectedResult;
  final List<String> allowedConcepts;
  final List<String> hints;

  /// Compatibility dengan student screen lama.
  int get order => curriculumOrder;

  factory DatabaseMission.fromMap(Map<String, dynamic> map) {
    final configuration = map['configuration'] is Map
        ? Map<String, dynamic>.from(map['configuration'] as Map)
        : <String, dynamic>{};

    final tables = <DatabaseTable>[];
    final rawTables = configuration['tables'];

    if (rawTables is List) {
      for (final item in rawTables) {
        if (item is Map) {
          tables.add(DatabaseTable.fromMap(Map<String, dynamic>.from(item)));
        }
      }
    }

    final rawExpected = configuration['expected_result'];

    final expectedResult = rawExpected is Map
        ? DatabaseExpectedResult.fromMap(Map<String, dynamic>.from(rawExpected))
        : const DatabaseExpectedResult(
            columns: [],
            rows: [],
            orderMatters: false,
          );

    final allowedConcepts =
        (configuration['allowed_concepts'] as List? ?? const ['SELECT'])
            .map((item) => item.toString().trim().toUpperCase())
            .where((item) => item.isNotEmpty)
            .toList();

    final hints = (configuration['hints'] as List? ?? const [])
        .map((item) => item.toString())
        .where((item) => item.trim().isNotEmpty)
        .toList();

    return DatabaseMission(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      objective: map['objective']?.toString() ?? '',
      difficulty: map['difficulty']?.toString() ?? 'beginner',
      curriculumOrder: (map['curriculum_order'] as num?)?.toInt() ?? 1,
      xpReward: (map['xp_reward'] as num?)?.toInt() ?? 20,
      tables: tables,
      expectedResult: expectedResult,
      allowedConcepts: allowedConcepts.isEmpty
          ? const ['SELECT']
          : allowedConcepts,
      hints: hints,
    );
  }
}

class DatabaseQueryResult {
  const DatabaseQueryResult({required this.columns, required this.rows});

  const DatabaseQueryResult.empty() : columns = const [], rows = const [];

  final List<String> columns;
  final List<Map<String, Object?>> rows;
}

class DatabaseEvaluation {
  const DatabaseEvaluation({
    required this.success,
    required this.score,
    required this.feedback,
    required this.queryResult,

    // Compatibility dengan engine lama yang sebelumnya sudah bekerja.
    this.stars,
    this.usedSelect = false,
    this.usedWhere = false,
    this.usedOrderBy = false,
  });

  final bool success;
  final int score;
  final String feedback;
  final DatabaseQueryResult queryResult;

  final int? stars;
  final bool usedSelect;
  final bool usedWhere;
  final bool usedOrderBy;

  String get starText {
    final resolvedStars =
        stars ??
        (success
            ? score >= 90
                  ? 3
                  : score >= 75
                  ? 2
                  : 1
            : 0);

    return switch (resolvedStars) {
      >= 3 => '★★★',
      2 => '★★☆',
      1 => '★☆☆',
      _ => '',
    };
  }
}
