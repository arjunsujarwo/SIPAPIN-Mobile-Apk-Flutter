import 'database_game_models.dart';

abstract final class DatabaseGameEngine {
  static DatabaseQueryResult execute({
    required String query,
    required List<DatabaseTable> tables,
  }) {
    final normalized = _normalizeQuery(query);

    if (normalized.isEmpty) {
      throw const FormatException('Tulis query SQL terlebih dahulu.');
    }

    if (!_startsWithKeyword(normalized, 'SELECT')) {
      throw const FormatException('Untuk misi ini gunakan query SELECT.');
    }

    _rejectUnsafeQuery(normalized);

    final parsed = _parseSelect(normalized);

    final table = tables.cast<DatabaseTable?>().firstWhere(
      (item) => item!.name.toLowerCase() == parsed.table.toLowerCase(),
      orElse: () => null,
    );

    if (table == null) {
      throw FormatException('Tabel "${parsed.table}" tidak ditemukan.');
    }

    var rows = table.rows.map((row) => Map<String, Object?>.from(row)).toList();

    if (parsed.where != null) {
      rows = rows.where((row) => _matchesWhere(row, parsed.where!)).toList();
    }

    if (parsed.orderBy != null) {
      final order = parsed.orderBy!;

      _ensureColumnExists(table, order.column);

      rows.sort((left, right) {
        final comparison = _compareValues(
          left[order.column],
          right[order.column],
        );

        return order.descending ? -comparison : comparison;
      });
    }

    late final List<String> columns;

    if (parsed.columns.length == 1 && parsed.columns.first == '*') {
      columns = List.of(table.columns);
    } else {
      columns = parsed.columns;

      for (final column in columns) {
        _ensureColumnExists(table, column);
      }
    }

    final projectedRows = rows
        .map((row) => {for (final column in columns) column: row[column]})
        .toList();

    return DatabaseQueryResult(columns: columns, rows: projectedRows);
  }

  static DatabaseEvaluation evaluate({
    required DatabaseMission mission,
    required String query,
  }) {
    try {
      final result = execute(query: query, tables: mission.tables);

      final normalized = _normalizeQuery(query).toUpperCase();

      final usedWhere = RegExp(r'\bWHERE\b').hasMatch(normalized);

      final usedOrderBy = RegExp(r'\bORDER\s+BY\b').hasMatch(normalized);

      const usedSelect = true;

      final columnsCorrect = _sameColumns(
        result.columns,
        mission.expectedResult.columns,
      );

      final rowsCorrect = _sameRows(result, mission.expectedResult);

      final success = columnsCorrect && rowsCorrect;

      var score = 0;

      if (columnsCorrect) {
        score += 30;
      }

      if (rowsCorrect) {
        score += 50;
      }

      if (success) {
        score += 20;
      }

      score = score.clamp(0, 100);

      final stars = !success
          ? 0
          : score >= 90
          ? 3
          : score >= 70
          ? 2
          : 1;

      return DatabaseEvaluation(
        success: success,
        score: score,
        stars: stars,
        feedback: _feedback(
          mission: mission,
          result: result,
          columnsCorrect: columnsCorrect,
          rowsCorrect: rowsCorrect,
        ),
        queryResult: result,
        usedSelect: usedSelect,
        usedWhere: usedWhere,
        usedOrderBy: usedOrderBy,
      );
    } on FormatException catch (error) {
      return DatabaseEvaluation(
        success: false,
        score: 0,
        stars: 0,
        feedback: error.message,
        queryResult: const DatabaseQueryResult(columns: [], rows: []),
        usedSelect: false,
        usedWhere: false,
        usedOrderBy: false,
      );
    } catch (_) {
      return const DatabaseEvaluation(
        success: false,
        score: 0,
        stars: 0,
        feedback: 'Query belum dapat dijalankan. Periksa kembali sintaks SQL.',
        queryResult: DatabaseQueryResult(columns: [], rows: []),
        usedSelect: false,
        usedWhere: false,
        usedOrderBy: false,
      );
    }
  }

  static String _normalizeQuery(String query) {
    var value = query.trim();

    if (value.endsWith(';')) {
      value = value.substring(0, value.length - 1);
    }

    return value.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static bool _startsWithKeyword(String query, String keyword) {
    return query.toUpperCase().startsWith('$keyword ') ||
        query.toUpperCase() == keyword;
  }

  static void _rejectUnsafeQuery(String query) {
    final upper = query.toUpperCase();

    const blocked = [
      'INSERT',
      'UPDATE',
      'DELETE',
      'DROP',
      'ALTER',
      'TRUNCATE',
      'CREATE',
      'GRANT',
      'REVOKE',
    ];

    for (final keyword in blocked) {
      if (RegExp('\\b$keyword\\b').hasMatch(upper)) {
        throw const FormatException(
          'SQL sandbox hanya mengizinkan query SELECT.',
        );
      }
    }
  }

  static _ParsedSelect _parseSelect(String query) {
    final match = RegExp(
      r'^SELECT\s+(.+?)\s+FROM\s+([A-Za-z_][A-Za-z0-9_]*)(?:\s+WHERE\s+(.+?))?(?:\s+ORDER\s+BY\s+([A-Za-z_][A-Za-z0-9_]*)(?:\s+(ASC|DESC))?)?$',
      caseSensitive: false,
    ).firstMatch(query);

    if (match == null) {
      throw const FormatException(
        'Sintaks belum dikenali. Gunakan pola SELECT ... FROM ... WHERE ... ORDER BY ...',
      );
    }

    final columnText = match.group(1)!.trim();

    final columns = columnText
        .split(',')
        .map((column) => column.trim())
        .where((column) => column.isNotEmpty)
        .toList();

    if (columns.isEmpty) {
      throw const FormatException('SELECT harus mempunyai kolom.');
    }

    for (final column in columns) {
      if (column != '*' &&
          !RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(column)) {
        throw FormatException(
          'Kolom "$column" belum didukung pada SQL sandbox.',
        );
      }
    }

    final whereText = match.group(3)?.trim();

    final where = whereText == null ? null : _parseWhere(whereText);

    final orderColumn = match.group(4)?.trim();

    final orderDirection = match.group(5)?.trim();

    return _ParsedSelect(
      columns: columns,
      table: match.group(2)!.trim(),
      where: where,
      orderBy: orderColumn == null
          ? null
          : _OrderBy(
              column: orderColumn,
              descending: orderDirection?.toUpperCase() == 'DESC',
            ),
    );
  }

  static _WhereCondition _parseWhere(String value) {
    final match = RegExp(
      r"^([A-Za-z_][A-Za-z0-9_]*)\s*(=|!=|<>|>=|<=|>|<)\s*(.+)$",
      caseSensitive: false,
    ).firstMatch(value);

    if (match == null) {
      throw const FormatException(
        'WHERE belum dikenali. Gunakan satu kondisi sederhana seperti kota = \'Jakarta\'.',
      );
    }

    final rawValue = match.group(3)!.trim();

    Object? parsedValue;

    if ((rawValue.startsWith("'") && rawValue.endsWith("'")) ||
        (rawValue.startsWith('"') && rawValue.endsWith('"'))) {
      parsedValue = rawValue.substring(1, rawValue.length - 1);
    } else if (rawValue.toUpperCase() == 'NULL') {
      parsedValue = null;
    } else {
      parsedValue = num.tryParse(rawValue);

      if (parsedValue == null) {
        throw const FormatException(
          'Nilai teks pada WHERE harus menggunakan tanda kutip.',
        );
      }
    }

    return _WhereCondition(
      column: match.group(1)!,
      operator: match.group(2)!,
      value: parsedValue,
    );
  }

  static bool _matchesWhere(Map<String, Object?> row, _WhereCondition where) {
    if (!row.containsKey(where.column)) {
      throw FormatException('Kolom "${where.column}" tidak ditemukan.');
    }

    final current = row[where.column];

    switch (where.operator) {
      case '=':
        return _equals(current, where.value);

      case '!=':
      case '<>':
        return !_equals(current, where.value);

      case '>':
        return _compareValues(current, where.value) > 0;

      case '<':
        return _compareValues(current, where.value) < 0;

      case '>=':
        return _compareValues(current, where.value) >= 0;

      case '<=':
        return _compareValues(current, where.value) <= 0;

      default:
        return false;
    }
  }

  static bool _equals(Object? left, Object? right) {
    if (left is num && right is num) {
      return left.toDouble() == right.toDouble();
    }

    return left == right;
  }

  static int _compareValues(Object? left, Object? right) {
    if (left == null && right == null) {
      return 0;
    }

    if (left == null) {
      return -1;
    }

    if (right == null) {
      return 1;
    }

    if (left is num && right is num) {
      return left.toDouble().compareTo(right.toDouble());
    }

    return left.toString().toLowerCase().compareTo(
      right.toString().toLowerCase(),
    );
  }

  static void _ensureColumnExists(DatabaseTable table, String column) {
    if (!table.columns.contains(column)) {
      throw FormatException(
        'Kolom "$column" tidak ditemukan pada tabel ${table.name}.',
      );
    }
  }

  static bool _sameColumns(List<String> actual, List<String> expected) {
    if (actual.length != expected.length) {
      return false;
    }

    for (var index = 0; index < actual.length; index++) {
      if (actual[index] != expected[index]) {
        return false;
      }
    }

    return true;
  }

  static bool _sameRows(
    DatabaseQueryResult actual,
    DatabaseExpectedResult expected,
  ) {
    if (actual.rows.length != expected.rows.length) {
      return false;
    }

    if (expected.orderMatters) {
      for (var index = 0; index < actual.rows.length; index++) {
        if (!_sameRow(
          actual.rows[index],
          expected.rows[index],
          expected.columns,
        )) {
          return false;
        }
      }

      return true;
    }

    final remaining = List<Map<String, Object?>>.from(expected.rows);

    for (final row in actual.rows) {
      final matchIndex = remaining.indexWhere(
        (expectedRow) => _sameRow(row, expectedRow, expected.columns),
      );

      if (matchIndex < 0) {
        return false;
      }

      remaining.removeAt(matchIndex);
    }

    return remaining.isEmpty;
  }

  static bool _sameRow(
    Map<String, Object?> left,
    Map<String, Object?> right,
    List<String> columns,
  ) {
    for (final column in columns) {
      if (!_equals(left[column], right[column])) {
        return false;
      }
    }

    return true;
  }

  static String _feedback({
    required DatabaseMission mission,
    required DatabaseQueryResult result,
    required bool columnsCorrect,
    required bool rowsCorrect,
  }) {
    if (columnsCorrect && rowsCorrect) {
      return 'Query menghasilkan data yang sesuai dengan kebutuhan misi. '
          'Bagus—kamu memvalidasi solusi berdasarkan hasil data, bukan sekadar bentuk query.';
    }

    if (!columnsCorrect && rowsCorrect) {
      return 'Baris data sudah sesuai, tetapi kolom output belum sesuai dengan yang diminta.';
    }

    if (columnsCorrect && !rowsCorrect) {
      return 'Kolom sudah benar, tetapi data yang dihasilkan belum sesuai. '
          'Periksa kembali filter atau urutan query.';
    }

    if (result.rows.isEmpty) {
      return 'Query berhasil dijalankan tetapi tidak menghasilkan data. '
          'Periksa nama tabel dan kondisi WHERE.';
    }

    return 'Hasil query belum sesuai objective "${mission.objective}". '
        'Periksa kolom SELECT, kondisi, dan urutan data.';
  }
}

class _ParsedSelect {
  const _ParsedSelect({
    required this.columns,
    required this.table,
    this.where,
    this.orderBy,
  });

  final List<String> columns;
  final String table;

  final _WhereCondition? where;
  final _OrderBy? orderBy;
}

class _WhereCondition {
  const _WhereCondition({
    required this.column,
    required this.operator,
    required this.value,
  });

  final String column;
  final String operator;
  final Object? value;
}

class _OrderBy {
  const _OrderBy({required this.column, required this.descending});

  final String column;
  final bool descending;
}
