import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models/student_learning_data.dart';

class StudentLearningRepository {
  StudentLearningRepository(this._client);

  final SupabaseClient _client;

  Future<Map<String, dynamic>> _invoke({
    required String action,
    Map<String, dynamic> payload = const {},
  }) async {
    final response = await _client.functions.invoke(
      'manage-courses',
      body: {'action': action, ...payload},
    );

    final data = response.data;
    if (response.status < 200 || response.status >= 300) {
      final message = data is Map ? data['error']?.toString() : null;
      throw Exception(message ?? 'Permintaan data belajar gagal diproses.');
    }
    if (data is! Map) {
      throw Exception('Format respons data belajar tidak valid.');
    }

    final result = Map<String, dynamic>.from(data);
    if (result.containsKey('error')) {
      throw Exception(result['error'].toString());
    }
    return result;
  }

  Future<StudentLearningDashboardData> getDashboard() async {
    final result = await _invoke(action: 'get_student_dashboard');
    final dashboard = result['data'];

    if (dashboard is! Map) {
      throw Exception('Format ringkasan belajar tidak valid.');
    }

    List<Map<String, dynamic>> readRows(String key) {
      final rows = dashboard[key];
      if (rows is! List) {
        throw Exception('Format data "$key" tidak valid.');
      }
      return rows
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }

    return (
      enrollments: readRows('enrollments'),
      activities: readRows('activities'),
    );
  }

  Future<void> enroll(String courseId) async {
    await _invoke(action: 'enroll_course', payload: {'course_id': courseId});
  }
}
