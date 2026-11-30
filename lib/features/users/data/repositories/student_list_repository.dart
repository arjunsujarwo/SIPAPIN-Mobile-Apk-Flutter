import 'package:supabase_flutter/supabase_flutter.dart';

class StudentListRepository {
  final SupabaseClient _client;

  StudentListRepository(this._client);

  Future<void> manageStudent({
    required String action,
    required String id,
    String? fullName,
  }) async {
    try {
      final response = await _client.functions.invoke(
        'manage-student',
        body: {
          'action': action,
          'id': id,
          'fullName': ?fullName,
        },
      );
      if (response.status < 200 || response.status >= 300) {
        final data = response.data;
        throw Exception(
          data is Map
              ? data['error'] ?? 'Permintaan gagal.'
              : 'Permintaan gagal.',
        );
      }
    } on FunctionException catch (error) {
      final details = error.details;
      throw Exception(
        details is Map
            ? details['error'] ?? 'Permintaan gagal.'
            : 'Permintaan gagal.',
      );
    }
  }

  Future<Map<String, dynamic>> getStudents({
    String search = '',
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _client.functions.invoke(
        'list-students',
        body: {'search': search.trim(), 'page': page, 'pageSize': pageSize},
      );

      final data = response.data;

      if (response.status < 200 || response.status >= 300) {
        final message = data is Map && data['error'] != null
            ? data['error'].toString()
            : 'Gagal mengambil daftar pengguna.';

        throw Exception(message);
      }

      if (data is! Map) {
        throw Exception('Format respons server tidak valid.');
      }

      return Map<String, dynamic>.from(data);
    } on FunctionException catch (error) {
      final details = error.details;

      if (details is Map && details['error'] != null) {
        throw Exception(details['error'].toString());
      }

      throw Exception(
        'Permintaan gagal (${error.status}). '
        'Periksa sesi login dan koneksi.',
      );
    }
  }

  Future<void> updateStudentStatus({
    required String nim,
    required String accountStatus,
  }) async {
    if (!['active', 'inactive'].contains(accountStatus)) {
      throw Exception('Status akun tidak valid.');
    }

    try {
      final response = await _client.functions.invoke(
        'update-student-status',
        body: {'nim': nim, 'accountStatus': accountStatus},
      );

      final data = response.data;

      if (response.status < 200 || response.status >= 300) {
        final message = data is Map && data['error'] != null
            ? data['error'].toString()
            : 'Gagal memperbarui status akun.';

        throw Exception(message);
      }
    } on FunctionException catch (error) {
      final details = error.details;

      if (details is Map && details['error'] != null) {
        throw Exception(details['error'].toString());
      }

      throw Exception('Permintaan gagal (${error.status}).');
    }
  }
}
