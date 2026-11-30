import 'package:supabase_flutter/supabase_flutter.dart';

class StudentRepository {
  final SupabaseClient _client;

  // Dependency injection: client diberikan dari luar.
  StudentRepository(this._client);

  Future<Map<String, dynamic>> createStudent({
    required String nim,
    required String fullName,
    required String password,
  }) async {
    try {
      // Edge Function memeriksa sesi dan role admin di server.
      final response = await _client.functions.invoke(
        'create-student',
        body: {
          'nim': nim.trim(),
          'fullName': fullName.trim(),
          'password': password,
        },
      );

      if (response.status < 200 || response.status >= 300) {
        final data = response.data;

        if (data is Map && data['error'] != null) {
          throw Exception(data['error'].toString());
        }

        throw Exception('Gagal membuat akun pengguna.');
      }

      final data = response.data;

      if (data is! Map<String, dynamic>) {
        throw Exception('Respons server tidak sesuai format.');
      }

      return data;
    } on FunctionException catch (error) {
      // Mengambil pesan kesalahan yang dikirim Edge Function.
      final details = error.details;

      if (details is Map && details['error'] != null) {
        throw Exception(details['error'].toString());
      }

      throw Exception(
        'Permintaan gagal (${error.status}): ${error.reasonPhrase ?? 'Kesalahan server'}',
      );
    }
  }
}
