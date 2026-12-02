import 'package:flutter/foundation.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

class CourseRepository {
  CourseRepository(this._client);

  final SupabaseClient _client;

  /// Memanggil Edge Function manage-courses.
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

      throw Exception(message ?? 'Permintaan gagal diproses.');
    }

    if (data is! Map) {
      throw Exception('Format respons server tidak valid.');
    }

    final result = Map<String, dynamic>.from(data);

    if (result.containsKey('error')) {
      throw Exception(result['error'].toString());
    }

    return result;
  }

  /// Mengambil kategori kursus.
  Future<List<Map<String, dynamic>>> getCategories() async {
    final result = await _invoke(action: 'list_categories');
    final data = result['data'];

    if (data is! List || data.any((item) => item is! Map)) {
      throw const FormatException('Format daftar kategori tidak valid.');
    }

    return data.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  /// Mengambil kursus dengan pencarian, filter, dan pagination.
  Future<Map<String, dynamic>> getCourses({
    String search = '',
    String status = '',
    String categoryId = '',
    int page = 1,
    int pageSize = 10,
  }) {
    return _invoke(
      action: 'list_courses',
      payload: {
        'search': search,
        'status': status,
        if (categoryId.trim().isNotEmpty) 'category_id': categoryId.trim(),
        'page': page,
        'pageSize': pageSize,
      },
    );
  }

  /// Menambahkan kategori.
  Future<Map<String, dynamic>> createCategory({
    required String name,
    String description = '',
  }) async {
    final result = await _invoke(
      action: 'create_category',
      payload: {'name': name, 'description': description},
    );

    return Map<String, dynamic>.from(result['data'] as Map);
  }

  /// Memperbarui kategori.
  Future<Map<String, dynamic>> updateCategory({
    required String id,
    required String name,
    String description = '',
  }) async {
    final result = await _invoke(
      action: 'update_category',
      payload: {'id': id, 'name': name, 'description': description},
    );

    return Map<String, dynamic>.from(result['data'] as Map);
  }

  /// Menghapus kategori.
  Future<void> deleteCategory(String id) async {
    await _invoke(action: 'delete_category', payload: {'id': id});
  }

  /// Menambahkan kursus.
  Future<Map<String, dynamic>> createCourse({
    required String title,
    required String slug,
    String description = '',
    String? categoryId,
    String? thumbnailUrl,
    String status = 'draft',
  }) async {
    final result = await _invoke(
      action: 'create_course',
      payload: {
        'title': title,
        'slug': slug,
        'description': description,
        'category_id': categoryId,
        'thumbnail_url': thumbnailUrl,
        'status': status,
      },
    );

    return Map<String, dynamic>.from(result['data'] as Map);
  }

  /// Memperbarui kursus.
  Future<Map<String, dynamic>> updateCourse({
    required String id,
    required String title,
    required String slug,
    String description = '',
    String? categoryId,
    String? thumbnailUrl,
    String status = 'draft',
  }) async {
    final result = await _invoke(
      action: 'update_course',
      payload: {
        'id': id,
        'title': title,
        'slug': slug,
        'description': description,
        'category_id': categoryId,
        'thumbnail_url': thumbnailUrl,
        'status': status,
      },
    );

    return Map<String, dynamic>.from(result['data'] as Map);
  }

  /// Menghapus kursus.
  Future<void> deleteCourse(String id) async {
    await _invoke(action: 'delete_course', payload: {'id': id});
  }

  /// Upload thumbnail kursus ke Supabase Storage.
  /// Mengembalikan path file yang disimpan.
  Future<String> uploadThumbnail({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final extension = fileName.split('.').last.toLowerCase();

    const allowedExtensions = {'jpg', 'jpeg', 'png'};

    if (!allowedExtensions.contains(extension)) {
      throw Exception('Format gambar harus JPG, JPEG, atau PNG.');
    }

    if (bytes.length > 5 * 1024 * 1024) {
      throw Exception('Ukuran gambar maksimal 5 MB.');
    }

    final contentType = extension == 'png' ? 'image/png' : 'image/jpeg';

    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');

    final path = 'courses/${DateTime.now().microsecondsSinceEpoch}_$safeName';

    await _client.storage
        .from('course-materials')
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );

    return path;
  }

  Future<String?> getThumbnailUrl(String? storagePath) async {
    if (storagePath == null || storagePath.trim().isEmpty) {
      return null;
    }

    final path = storagePath.trim();
    final uri = Uri.tryParse(path);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      return path;
    }

    try {
      debugPrint('Thumbnail bucket: course-materials');
      debugPrint('Thumbnail path: "$path"');
      debugPrint('Supabase user ID: ${_client.auth.currentUser?.id}');
      debugPrint('Supabase session: ${_client.auth.currentSession != null}');
      debugPrint('Thumbnail path: $path');
      final url = await _client.storage
          .from('course-materials')
          .createSignedUrl(path, 3600);

      debugPrint('Signed URL berhasil dibuat.');
      return url;
    } catch (error) {
      debugPrint('Gagal membuat signed URL untuk "$path": $error');
      return null;
    }
  }
}
