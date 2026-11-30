import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/uiux_game_models.dart';

class UiUxGameRepository {
  UiUxGameRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<UiUxMission>> getPublishedMissions() async {
    final rows = await _client
        .from('arena_game_missions')
        .select()
        .eq('category', 'uiux')
        .inFilter('game_type', [
          'design_review',
          'visual_hotspot',
          'component_builder',
          'accessibility_audit',
          'user_flow_builder',
          'ux_case_study',
        ])
        .eq('is_published', true)
        .order('curriculum_order')
        .order('created_at');

    return [
      for (final row in rows)
        UiUxMission.fromMap(Map<String, dynamic>.from(row)),
    ];
  }

  Future<List<UiUxMission>> getAdminMissions() async {
    final rows = await _client
        .from('arena_game_missions')
        .select()
        .eq('category', 'uiux')
        .inFilter('game_type', [
          'design_review',
          'visual_hotspot',
          'component_builder',
          'accessibility_audit',
          'user_flow_builder',
          'ux_case_study',
        ])
        .order('curriculum_order')
        .order('created_at');

    return [
      for (final row in rows)
        UiUxMission.fromMap(Map<String, dynamic>.from(row)),
    ];
  }

  Future<List<UiUxPlayerProgress>> getProgress() async {
    final user = _client.auth.currentUser;

    if (user == null) {
      return const [];
    }

    final rows = await _client
        .from('arena_game_progress')
        .select(
          'mission_id, completed, score, stars, '
          'attempts, xp_awarded, last_result',
        )
        .eq('user_id', user.id);

    return [
      for (final row in rows)
        UiUxPlayerProgress.fromMap(Map<String, dynamic>.from(row)),
    ];
  }

  Future<UiUxPlayerProgress> submitProgress({
    required String missionId,
    required bool completed,
    required int score,
    required int stars,
    required int xpAwarded,
    required Map<String, dynamic> result,
  }) async {
    final response = await _client.rpc(
      'submit_uiux_progress',
      params: {
        'p_mission_id': missionId,
        'p_completed': completed,
        'p_score': score,
        'p_stars': stars,
        'p_xp_awarded': xpAwarded,
        'p_result': result,
      },
    );

    if (response is! List || response.isEmpty) {
      throw StateError('Response penyimpanan progress UI/UX kosong.');
    }

    return UiUxPlayerProgress.fromMap(
      Map<String, dynamic>.from(response.first as Map),
    );
  }

  Future<int> nextCurriculumOrder() async {
    final rows = await _client
        .from('arena_game_missions')
        .select('curriculum_order')
        .eq('category', 'uiux')
        .eq('game_type', 'design_review')
        .order('curriculum_order', ascending: false)
        .limit(1);

    if (rows.isEmpty) {
      return 1;
    }

    final last = (rows.first['curriculum_order'] as num?)?.toInt() ?? 0;

    return last + 1;
  }

  Future<void> saveMission(
    UiUxMission mission, {
    required bool creating,
  }) async {
    final validation = mission.validationError;

    if (validation != null) {
      throw ArgumentError(validation);
    }

    if (creating) {
      await _client
          .from('arena_game_missions')
          .insert(mission.toMap())
          .select('id')
          .single();

      return;
    }

    await _client
        .from('arena_game_missions')
        .update({
          ...mission.toMap(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', mission.id)
        .select('id')
        .single();
  }

  Future<void> deleteMission(String id) async {
    await _client
        .from('arena_game_missions')
        .delete()
        .eq('id', id)
        .select('id')
        .single();
  }

  Future<void> setPublished(String id, bool published) async {
    await _client
        .from('arena_game_missions')
        .update({
          'is_published': published,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', id)
        .select('id')
        .single();
  }
}
