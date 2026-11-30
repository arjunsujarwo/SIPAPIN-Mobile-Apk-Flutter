import 'package:flutter/foundation.dart';

import '../../../../core/errors/user_error_message.dart';

import '../../data/repositories/student_learning_repository.dart';
import '../../domain/models/student_learning_data.dart';

class StudentLearningProvider extends ChangeNotifier {
  StudentLearningProvider(this._repository);

  final StudentLearningRepository _repository;

  List<StudentCourseEnrollment> _enrollments = [];
  List<StudentLearningActivity> _activities = [];
  final Set<String> _enrolledCourseIds = {};
  bool _isLoading = false;
  String? _errorMessage;
  final Set<String> _enrollingCourseIds = {};
  String? _accountScope;
  bool _hasAccountBinding = false;
  bool _isDisposed = false;
  int _accountGeneration = 0;
  int _dashboardRequest = 0;

  List<StudentCourseEnrollment> get enrollments =>
      List.unmodifiable(_enrollments);
  List<StudentLearningActivity> get activities =>
      List.unmodifiable(_activities);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  int get averageProgressPercent {
    if (_enrollments.isEmpty) return 0;
    final total = _enrollments.fold<int>(
      0,
      (sum, enrollment) => sum + enrollment.progressPercent,
    );
    return (total / _enrollments.length).round();
  }

  bool isEnrolled(String courseId) => _enrolledCourseIds.contains(courseId);

  bool isEnrolling(String courseId) => _enrollingCourseIds.contains(courseId);

  /// App-owned instances bind their cache to the signed-in account. A null
  /// binding represents a signed-out session and never starts a request.
  /// Instances used directly without a binding retain their original behavior.
  void setAccountScope(String? value) {
    if (_isDisposed) return;
    final trimmed = value?.trim();
    final scope = trimmed == null || trimmed.isEmpty ? null : trimmed;
    if (_hasAccountBinding && scope == _accountScope) return;
    _hasAccountBinding = true;
    _accountScope = scope;
    _accountGeneration++;
    final hadVisibleState =
        _enrollments.isNotEmpty ||
        _activities.isNotEmpty ||
        _enrolledCourseIds.isNotEmpty ||
        _enrollingCourseIds.isNotEmpty ||
        _isLoading ||
        _errorMessage != null;
    _enrollments = [];
    _activities = [];
    _enrolledCourseIds.clear();
    _enrollingCourseIds.clear();
    _isLoading = false;
    _errorMessage = null;
    if (hadVisibleState) notifyListeners();
  }

  bool get _canRequest =>
      !_isDisposed && (!_hasAccountBinding || _accountScope != null);

  bool _isCurrentAccount(int generation) =>
      _canRequest && generation == _accountGeneration;

  Future<void> loadDashboard() async {
    if (!_canRequest) return;
    final generation = _accountGeneration;
    final request = ++_dashboardRequest;
    bool isCurrent() =>
        _isCurrentAccount(generation) && request == _dashboardRequest;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (!isCurrent()) return;
      final dashboard = await _repository.getDashboard();
      if (!isCurrent()) return;
      final enrollments = dashboard.enrollments
          .map(StudentCourseEnrollment.fromMap)
          .toList();
      final activities = dashboard.activities
          .map(StudentLearningActivity.fromMap)
          .toList();
      _enrollments = enrollments;
      _activities = activities;
      _enrolledCourseIds
        ..clear()
        ..addAll(_enrollments.map((enrollment) => enrollment.courseId));
    } catch (error) {
      if (isCurrent()) {
        _errorMessage = operationErrorMessage(
          error,
          action: 'Memuat data belajar',
        );
      }
    } finally {
      if (isCurrent()) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> enroll(String courseId) async {
    if (!_canRequest || isEnrolled(courseId) || isEnrolling(courseId)) {
      return false;
    }
    final generation = _accountGeneration;

    _enrollingCourseIds.add(courseId);
    _errorMessage = null;
    notifyListeners();

    try {
      if (!_isCurrentAccount(generation)) return false;
      await _repository.enroll(courseId);
      if (!_isCurrentAccount(generation)) return false;
      _enrolledCourseIds.add(courseId);
      await loadDashboard();
      return _isCurrentAccount(generation);
    } catch (error) {
      if (_isCurrentAccount(generation)) {
        _errorMessage = operationErrorMessage(
          error,
          action: 'Memuat data belajar',
        );
      }
      return false;
    } finally {
      if (_isCurrentAccount(generation)) {
        _enrollingCourseIds.remove(courseId);
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _accountGeneration++;
    super.dispose();
  }
}
