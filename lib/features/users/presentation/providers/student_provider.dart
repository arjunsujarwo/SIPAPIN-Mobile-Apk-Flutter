import 'package:flutter/foundation.dart';

import '../../../../core/errors/user_error_message.dart';

import '../../data/repositories/student_repository.dart';
import '../../data/repositories/student_list_repository.dart';
import '../../domain/models/student.dart';

class StudentProvider extends ChangeNotifier {
  final StudentRepository _repository;
  final StudentListRepository _listRepository;

  StudentProvider(this._repository, this._listRepository);

  // State tambah mahasiswa.
  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;

  // State daftar mahasiswa.
  List<Student> _students = [];
  bool _isLoadingList = false;
  String? _listErrorMessage;
  int _totalStudents = 0;
  int _currentPage = 1;
  final int _pageSize = 20;
  String _searchQuery = '';

  List<Student> get students => List.unmodifiable(_students);
  bool get isLoadingList => _isLoadingList;
  String? get listErrorMessage => _listErrorMessage;
  int get totalStudents => _totalStudents;
  int get currentPage => _currentPage;
  int get pageSize => _pageSize;
  String get searchQuery => _searchQuery;

  int get totalPages =>
      _totalStudents == 0 ? 1 : (_totalStudents / _pageSize).ceil();

  bool get hasPreviousPage => _currentPage > 1;
  bool get hasNextPage => _currentPage < totalPages;

  Future<bool> createStudent({
    required String nim,
    required String fullName,
    required String password,
  }) async {
    if (_isLoading) return false;

    _isLoading = true;
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();

    try {
      await _repository.createStudent(
        nim: nim,
        fullName: fullName,
        password: password,
      );

      _successMessage = 'Akun mahasiswa berhasil dibuat.';

      // Muat ulang daftar setelah akun berhasil dibuat.
      await loadStudents(page: 1, notifyOnStart: false);
      return true;
    } catch (error) {
      _errorMessage = _extractErrorMessage(error);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadStudents({int? page, bool notifyOnStart = true}) async {
    if (_isLoadingList) return;

    _isLoadingList = true;
    _listErrorMessage = null;

    if (notifyOnStart) notifyListeners();

    try {
      final result = await _listRepository.getStudents(
        search: _searchQuery,
        page: page ?? _currentPage,
        pageSize: _pageSize,
      );

      final rawStudents = result['students'];

      if (rawStudents is! List) {
        throw Exception('Data daftar pengguna tidak valid.');
      }

      _students = rawStudents
          .whereType<Map>()
          .map((item) => Student.fromMap(Map<String, dynamic>.from(item)))
          .toList();

      _totalStudents = (result['total'] as num?)?.toInt() ?? 0;
      _currentPage = (result['page'] as num?)?.toInt() ?? 1;
    } catch (error) {
      _listErrorMessage = _extractErrorMessage(error);
    } finally {
      _isLoadingList = false;
      notifyListeners();
    }
  }

  Future<void> searchStudents(String query) async {
    _searchQuery = query.trim();
    _currentPage = 1;
    await loadStudents(page: 1);
  }

  Future<void> goToPage(int page) async {
    if (page < 1 || page > totalPages || _isLoadingList) return;
    await loadStudents(page: page);
  }

  void clearMessages() {
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();
  }

  String _extractErrorMessage(Object error) =>
      operationErrorMessage(error, action: 'Mengelola pengguna');

  Future<bool> manageStudent({
    required String action,
    required String id,
    String? fullName,
  }) async {
    if (_isLoading) return false;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _listRepository.manageStudent(
        action: action,
        id: id,
        fullName: fullName,
      );
      await loadStudents(
        page: action == 'delete' ? 1 : _currentPage,
        notifyOnStart: false,
      );
      return true;
    } catch (error) {
      _errorMessage = _extractErrorMessage(error);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateStudentStatus({
    required String nim,
    required String accountStatus,
  }) async {
    _errorMessage = null;
    _successMessage = null;

    try {
      await _listRepository.updateStudentStatus(
        nim: nim,
        accountStatus: accountStatus,
      );

      _successMessage = accountStatus == 'active'
          ? 'Akun mahasiswa berhasil diaktifkan.'
          : 'Akun mahasiswa berhasil dinonaktifkan.';

      await loadStudents(page: _currentPage, notifyOnStart: false);

      return true;
    } catch (error) {
      _errorMessage = _extractErrorMessage(error);
      notifyListeners();
      return false;
    }
  }
}
