import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/database_game_models.dart';

class DatabasePlayerProgress {
  const DatabasePlayerProgress({
    required this.missionId,
    required this.completed,
    required this.score,
    required this.stars,
    required this.attempts,
    required this.xpAwarded,
    this.lastResult = const {},
  });

  final String missionId;
  final bool completed;
  final int score;
  final int stars;
  final int attempts;
  final int xpAwarded;

  /// Authoritative outcome of the latest attempt; totals above remain best-ever.
  final Map<String, dynamic> lastResult;

  factory DatabasePlayerProgress.fromMap(Map<String, dynamic> map) {
    return DatabasePlayerProgress(
      missionId: map['mission_id']?.toString() ?? '',
      completed: map['completed'] == true,
      score: (map['score'] as num?)?.toInt() ?? 0,
      stars: (map['stars'] as num?)?.toInt() ?? 0,
      attempts: (map['attempts'] as num?)?.toInt() ?? 0,
      xpAwarded: (map['xp_awarded'] as num?)?.toInt() ?? 0,
      lastResult: map['last_result'] is Map
          ? Map<String, dynamic>.from(map['last_result'] as Map)
          : const {},
    );
  }
}

class DatabaseGameRepository {
  DatabaseGameRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<DatabaseMission>> getPublishedMissions() async {
    final rows = await _client
        .from('arena_game_missions')
        .select()
        .eq('category', 'database')
        .eq('game_type', 'sql_query')
        .eq('is_published', true)
        .order('curriculum_order')
        .order('created_at');

    return [
      for (final row in rows)
        DatabaseMission.fromMap(Map<String, dynamic>.from(row)),
    ];
  }

  Future<List<DatabasePlayerProgress>> getProgress() async {
    final user = _client.auth.currentUser;

    if (user == null) {
      return const <DatabasePlayerProgress>[];
    }

    final rows = await _client
        .from('arena_game_progress')
        .select(
          'mission_id, completed, score, stars, attempts, xp_awarded, last_result',
        )
        .eq('user_id', user.id);

    return [
      for (final row in rows)
        DatabasePlayerProgress.fromMap(Map<String, dynamic>.from(row)),
    ];
  }

  Future<DatabasePlayerProgress> submitProgress({
    required String missionId,
    required bool completed,
    required int score,
    required int stars,
    required int xpAwarded,
    required Map<String, dynamic> bestResult,
  }) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw StateError(
        'User harus login untuk menyimpan progress Database Detective.',
      );
    }

    final response = await _client.rpc(
      'submit_database_progress',
      params: {
        'p_mission_id': missionId,
        'p_completed': completed,
        'p_score': score,
        'p_stars': stars,
        'p_xp_awarded': xpAwarded,
        'p_best_result': bestResult,
      },
    );

    if (response is! List || response.isEmpty) {
      throw StateError(
        'Progress berhasil dikirim tetapi response Supabase kosong.',
      );
    }

    return DatabasePlayerProgress.fromMap(
      Map<String, dynamic>.from(response.first as Map),
    );
  }
}
