import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/arena_quiz.dart';

class ArenaQuizRepository {
  ArenaQuizRepository(this.client);

  final SupabaseClient client;
  static const _pageSize = 500;

  Future<List<ArenaQuizQuestion>> questions(
    String category, {
    bool admin = false,
  }) async {
    _checkCategory(category);
    final questions = <String, ArenaQuizQuestion>{};
    for (var offset = 0; ; offset += _pageSize) {
      final List rows;
      if (admin) {
        rows = await client
            .from('arena_quiz_questions')
            .select()
            .eq('category', category)
            .order('level_number')
            .order('id')
            .range(offset, offset + _pageSize - 1);
      } else {
        rows =
            await client.rpc(
                  'arena_list_quiz_questions',
                  params: {
                    'p_category': category,
                    'p_offset': offset,
                    'p_limit': _pageSize,
                  },
                )
                as List;
      }
      for (final row in rows) {
        final map = Map<String, dynamic>.from(row as Map);
        // Answers are delivered by grading, never by student question lists.
        if (!admin) {
          map.remove('correct_index');
          map.remove('explanation');
        }
        final question = ArenaQuizQuestion.fromMap(map);
        questions[question.id] = question;
      }
      if (rows.length < _pageSize) return questions.values.toList();
    }
  }

  Future<List<ArenaQuizProgress>> progress(
    String category, {
    bool admin = false,
  }) async {
    _checkCategory(category);
    // Repeated page-boundary rows must not inflate the displayed XP totals.
    final progress = <(String, String), ArenaQuizProgress>{};
    for (var offset = 0; ; offset += _pageSize) {
      final rows =
          await client.rpc(
                'arena_quiz_progress',
                params: {
                  'p_category': category,
                  'p_admin': admin,
                  'p_offset': offset,
                  'p_limit': _pageSize,
                },
              )
              as List;
      for (final row in rows) {
        final completion = ArenaQuizProgress.fromMap(
          Map<String, dynamic>.from(row as Map),
        );
        progress[(completion.userId, completion.questionId)] = completion;
      }
      if (rows.length < _pageSize) return progress.values.toList();
    }
  }

  Future<Map<String, dynamic>> submit(String questionId, int choice) async {
    _checkId(questionId);
    if (choice < 0 || choice >= 6) {
      throw ArgumentError('Pilihan jawaban tidak valid.');
    }
    final result = await client.rpc(
      'arena_submit_quiz',
      params: {'p_question_id': questionId, 'p_choice': choice},
    );
    return Map<String, dynamic>.from(result as Map);
  }

  Future<void> saveQuestion(
    ArenaQuizQuestion question, {
    bool creating = false,
  }) async {
    final error = question.validationError;
    if (error != null) throw ArgumentError(error);
    if (creating) {
      await client
          .from('arena_quiz_questions')
          .insert(question.toMap())
          .select('id')
          .single();
    } else {
      _checkId(question.id);
      await client
          .from('arena_quiz_questions')
          .update(question.toMap())
          .eq('id', question.id)
          .select('id')
          .single();
    }
  }

  Future<void> deleteQuestion(String id) async {
    _checkId(id);
    await client
        .from('arena_quiz_questions')
        .delete()
        .eq('id', id)
        .select('id')
        .single();
  }

  Future<void> setPublished(String id, bool published) async {
    _checkId(id);
    await client
        .from('arena_quiz_questions')
        .update({'is_published': published})
        .eq('id', id)
        .select('id')
        .single();
  }

  static void _checkCategory(String category) {
    if (ArenaQuizCategory.fromId(category) == null) {
      throw ArgumentError('Kategori arena tidak dikenal.');
    }
  }

  static void _checkId(String id) {
    if (id.trim().isEmpty) throw ArgumentError('ID soal wajib diisi.');
  }
}
