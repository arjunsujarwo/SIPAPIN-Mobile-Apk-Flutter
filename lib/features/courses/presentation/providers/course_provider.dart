import 'package:flutter/foundation.dart';

import '../../../../core/errors/user_error_message.dart';

import '../../data/repositories/course_repository.dart';
import '../../domain/models/course.dart';

class CourseProvider extends ChangeNotifier {
  CourseProvider(this._repository);

  final CourseRepository _repository;

  // State daftar kursus.
  List<Course> _courses = [];
  List<Map<String, dynamic>> _categories = [];

  bool _isLoading = false;
  bool _isLoadingCategories = false;
  bool _isSaving = false;
  String? _errorMessage;
  String? _categoryErrorMessage;

  String _search = '';
  String _statusFilter = '';
  String _categoryFilter = '';
  int _courseRequestId = 0;
  int _categoryRequestId = 0;
  int _currentPage = 1;
  final int _pageSize = 10;
  int _totalCourses = 0;
  int _totalPages = 0;

  List<Course> get courses => List.unmodifiable(_courses);
  List<Map<String, dynamic>> get categories => List.unmodifiable(_categories);

  bool get isLoading => _isLoading;
  bool get isLoadingCategories => _isLoadingCategories;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  String? get categoryErrorMessage => _categoryErrorMessage;

  String get search => _search;
  String get statusFilter => _statusFilter;
  String get categoryFilter => _categoryFilter;
  int get currentPage => _currentPage;
  int get pageSize => _pageSize;
  int get totalCourses => _totalCourses;
  int get totalPages => _totalPages;

  bool get hasPreviousPage => _currentPage > 1;
  bool get hasNextPage => _currentPage < _totalPages;

  Future<void> loadCourses({bool resetPage = false}) async {
    if (resetPage) _currentPage = 1;
    final requestId = ++_courseRequestId;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _repository.getCourses(
        search: _search,
        status: _statusFilter,
        categoryId: _categoryFilter,
        page: _currentPage,
        pageSize: _pageSize,
      );
      if (requestId != _courseRequestId) return;

      final rawCourses = result['data'];

      _courses = rawCourses is List
          ? rawCourses
                .whereType<Map>()
                .map((item) => Course.fromJson(Map<String, dynamic>.from(item)))
                .toList()
          : [];

      _totalCourses = (result['total'] as num?)?.toInt() ?? 0;
      _totalPages = (result['totalPages'] as num?)?.toInt() ?? 0;

      // Jika data berkurang dan halaman saat ini tidak tersedia,
      // kembali ke halaman terakhir yang valid.
      if (_totalPages > 0 && _currentPage > _totalPages) {
        _currentPage = _totalPages;
        await loadCourses();
        return;
      }
    } catch (error) {
      if (requestId == _courseRequestId) {
        _errorMessage = _readError(error);
      }
    } finally {
      if (requestId == _courseRequestId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadCategories() async {
    final requestId = ++_categoryRequestId;
    _isLoadingCategories = true;
    _categoryErrorMessage = null;
    notifyListeners();

    try {
      final categories = await _repository.getCategories();
      if (requestId != _categoryRequestId) return;
      _categories = categories;
    } catch (error) {
      if (requestId == _categoryRequestId) {
        _categoryErrorMessage = _readError(error);
      }
    } finally {
      if (requestId == _categoryRequestId) {
        _isLoadingCategories = false;
        notifyListeners();
      }
    }
  }

  Future<void> searchCourses(String value) async {
    _search = value.trim();
    await loadCourses(resetPage: true);
  }

  Future<void> filterByStatus(String value) async {
    _statusFilter = value;
    await loadCourses(resetPage: true);
  }

  /// Opens a management view without carrying an earlier view's filters.
  Future<void> resetFilters({String status = ''}) async {
    _search = '';
    _categoryFilter = '';
    _statusFilter = status;
    await loadCourses(resetPage: true);
  }

  Future<void> filterByCategory(String value, {String? search}) async {
    _categoryFilter = value.trim();
    if (search != null) _search = search.trim();
    await loadCourses(resetPage: true);
  }

  Future<void> nextPage() async {
    if (!hasNextPage || _isLoading) return;

    _currentPage++;
    await loadCourses();
  }

  Future<void> previousPage() async {
    if (!hasPreviousPage || _isLoading) return;

    _currentPage--;
    await loadCourses();
  }

  Future<bool> createCourse({
    required String title,
    required String slug,
    String description = '',
    String? categoryId,
    String? thumbnailUrl,
    String status = 'draft',
  }) async {
    return _save(() async {
      await _repository.createCourse(
        title: title,
        slug: slug,
        description: description,
        categoryId: categoryId,
        thumbnailUrl: thumbnailUrl,
        status: status,
      );

      _currentPage = 1;
      await loadCourses();
    });
  }

  Future<bool> updateCourse({
    required String id,
    required String title,
    required String slug,
    String description = '',
    String? categoryId,
    String? thumbnailUrl,
    String status = 'draft',
  }) async {
    return _save(() async {
      await _repository.updateCourse(
        id: id,
        title: title,
        slug: slug,
        description: description,
        categoryId: categoryId,
        thumbnailUrl: thumbnailUrl,
        status: status,
      );

      await loadCourses();
    });
  }

  Future<bool> deleteCourse(String id) async {
    return _save(() async {
      await _repository.deleteCourse(id);
      await loadCourses();
    });
  }

  Future<bool> createCategory({
    required String name,
    String description = '',
  }) async {
    return _save(() async {
      await _repository.createCategory(name: name, description: description);

      await loadCategories();
    });
  }

  Future<bool> updateCategory({
    required String id,
    required String name,
    String description = '',
  }) async {
    return _save(() async {
      await _repository.updateCategory(
        id: id,
        name: name,
        description: description,
      );

      await loadCategories();
    });
  }

  Future<bool> deleteCategory(String id) async {
    return _save(() async {
      await _repository.deleteCategory(id);
      await loadCategories();
    });
  }

  Future<bool> _save(Future<void> Function() operation) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await operation();
      return true;
    } catch (error) {
      _errorMessage = _readError(error);
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  String _readError(Object error) {
    return operationErrorMessage(error, action: 'Memproses data');
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<String> uploadThumbnail({
    required Uint8List bytes,
    required String fileName,
  }) {
    return _repository.uploadThumbnail(bytes: bytes, fileName: fileName);
  }

  Future<String?> getThumbnailUrl(String? storagePath) {
    return _repository.getThumbnailUrl(storagePath);
  }
}
