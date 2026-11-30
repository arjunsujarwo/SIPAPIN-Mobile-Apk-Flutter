import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models/course_learning_content.dart';

class CourseLearningRepository {
  CourseLearningRepository(this._client);

  final SupabaseClient _client;

  Future<Map<String, dynamic>> _invoke(
    String action, {
    Map<String, dynamic> payload = const {},
  }) async {
    final response = await _client.functions.invoke(
      'manage-courses',
      body: {'action': action, ...payload},
    );
    final data = response.data;

    if (response.status < 200 || response.status >= 300) {
      final message = data is Map ? data['error']?.toString() : null;
      throw Exception(message ?? 'Permintaan konten kursus gagal.');
    }
    if (data is! Map) {
      throw Exception('Format respons konten kursus tidak valid.');
    }

    final result = Map<String, dynamic>.from(data);
    if (result.containsKey('error')) {
      throw Exception(result['error'].toString());
    }
    return result;
  }

  Future<CourseLearningContent> loadStudentCourse(String courseId) async {
    final result = await _invoke(
      'get_course_learning',
      payload: {'course_id': courseId},
    );
    final data = result['data'];
    if (data is! Map) {
      throw Exception('Format ruang belajar tidak valid.');
    }
    return CourseLearningContent.fromMap(Map<String, dynamic>.from(data));
  }

  Future<Map<String, dynamic>> completeLesson(String lessonId) async {
    final result = await _invoke(
      'complete_lesson',
      payload: {'lesson_id': lessonId},
    );
    final data = result['data'];
    if (data is! Map) {
      throw Exception('Format progres materi tidak valid.');
    }
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> submitChallenge({
    required String challengeId,
    required List<String> blocks,
  }) async {
    final result = await _invoke(
      'submit_challenge',
      payload: {'challenge_id': challengeId, 'blocks': blocks},
    );
    final data = result['data'];
    if (data is! Map) {
      throw Exception('Format hasil tantangan tidak valid.');
    }
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> loadAdminContent(String courseId) async {
    final result = await _invoke(
      'list_course_content_admin',
      payload: {'course_id': courseId},
    );
    final data = result['data'];
    if (data is! Map) {
      throw Exception('Format konten admin tidak valid.');
    }
    return Map<String, dynamic>.from(data);
  }

  Future<void> saveLesson({
    String? id,
    required String courseId,
    required String title,
    required String description,
    required String contentText,
    required String videoUrl,
    required String resourceUrl,
    required int sortOrder,
    bool isPublished = true,
    List<LessonReflection> reflectionPrompts = const [],
  }) async {
    final payload = <String, dynamic>{
      'course_id': courseId,
      'title': title,
      'description': description,
      'content_text': contentText,
      'video_url': videoUrl,
      'resource_url': resourceUrl,
      'sort_order': sortOrder,
      'is_published': isPublished,
      'reflection_prompts': reflectionPrompts
          .map((item) => item.toJson())
          .toList(),
    };
    if (id != null) payload['id'] = id;

    await _invoke(
      id == null ? 'create_lesson' : 'update_lesson',
      payload: payload,
    );
  }

  Future<void> deleteLesson(String id) async {
    await _invoke('delete_lesson', payload: {'id': id});
  }

  Future<void> saveLearningSettings({
    required String courseId,
    required int focusDurationMinutes,
  }) async {
    await _invoke(
      'update_learning_settings',
      payload: {
        'course_id': courseId,
        'focus_duration_minutes': focusDurationMinutes,
      },
    );
  }

  Future<void> saveChallenge({
    String? id,
    required String courseId,
    required String lessonId,
    required String title,
    required String description,
    required List<String> availableBlocks,
    required List<String> solutionBlocks,
    required int sortOrder,
    bool isPublished = true,
  }) async {
    final payload = <String, dynamic>{
      'course_id': courseId,
      'lesson_id': lessonId,
      'title': title,
      'description': description,
      'available_blocks': availableBlocks,
      'solution_blocks': solutionBlocks,
      'sort_order': sortOrder,
      'is_published': isPublished,
    };
    if (id != null) payload['id'] = id;

    await _invoke(
      id == null ? 'create_challenge' : 'update_challenge',
      payload: payload,
    );
  }

  Future<void> deleteChallenge(String id) async {
    await _invoke('delete_challenge', payload: {'id': id});
  }
}
