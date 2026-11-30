import 'package:flutter/foundation.dart';

import '../../../../core/errors/user_error_message.dart';

import '../../data/repositories/course_learning_repository.dart';
import '../../domain/models/course_learning_content.dart';

class CourseLearningProvider extends ChangeNotifier {
  CourseLearningProvider(this._repository);

  final CourseLearningRepository _repository;
  bool _isDisposed = false;
  int _loadRequestId = 0;
  int _adminLoadRequestId = 0;
  int _adminSaveRequestId = 0;
  String? _adminCourseId;

  /// Keeps each course route independent while using the same data source.
  CourseLearningProvider createScoped() => CourseLearningProvider(_repository);

  @override
  void notifyListeners() {
    if (!_isDisposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  CourseLearningContent? _content;
  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;
  String? _feedbackMessage;
  bool? _lastAnswerCorrect;
  String? _generatedPython;
  String? _loadedCourseId;
  List<Map<String, dynamic>> _adminLessons = [];
  List<Map<String, dynamic>> _adminChallenges = [];
  Map<String, dynamic> _adminSettings = {};

  CourseLearningContent? get content => _content;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  String? get feedbackMessage => _feedbackMessage;
  bool? get lastAnswerCorrect => _lastAnswerCorrect;
  String? get generatedPython => _generatedPython;
  List<Map<String, dynamic>> get adminLessons =>
      List.unmodifiable(_adminLessons);
  List<Map<String, dynamic>> get adminChallenges =>
      List.unmodifiable(_adminChallenges);
  bool get supportsLearningAuthoring {
    final value = _adminSettings['focus_duration_minutes'];
    return value is num && value >= 5 && value <= 60 && value == value.toInt();
  }

  int get focusDurationMinutes {
    final value = _adminSettings['focus_duration_minutes'];
    return value is num && value >= 5 && value <= 60 && value == value.toInt()
        ? value.toInt()
        : 10;
  }

  Future<void> loadAdminContent(String courseId) async {
    if (_isDisposed) return;
    final requestId = ++_adminLoadRequestId;
    if (_adminCourseId != courseId) {
      _adminCourseId = courseId;
      _adminLessons = [];
      _adminChallenges = [];
      _adminSettings = {};
      _adminSaveRequestId++;
      _isSaving = false;
    }
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final data = await _repository.loadAdminContent(courseId);
      if (_isDisposed || requestId != _adminLoadRequestId) return;
      final lessons = _readRows(data['lessons']);
      final challenges = _readRows(data['challenges']);
      final settings = data['settings'];
      _adminLessons = lessons;
      _adminChallenges = challenges;
      _adminSettings = settings is Map
          ? Map<String, dynamic>.from(settings)
          : {};
    } catch (error) {
      if (!_isDisposed && requestId == _adminLoadRequestId) {
        _errorMessage = _readError(error);
      }
    } finally {
      if (!_isDisposed && requestId == _adminLoadRequestId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> saveLesson({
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
  }) {
    return _adminSave(courseId, () async {
      await _repository.saveLesson(
        id: id,
        courseId: courseId,
        title: title,
        description: description,
        contentText: contentText,
        videoUrl: videoUrl,
        resourceUrl: resourceUrl,
        sortOrder: sortOrder,
        isPublished: isPublished,
        reflectionPrompts: reflectionPrompts,
      );
    });
  }

  Future<bool> deleteLesson(String id, String courseId) {
    return _adminSave(courseId, () async {
      await _repository.deleteLesson(id);
    });
  }

  Future<bool> saveChallenge({
    String? id,
    required String courseId,
    required String lessonId,
    required String title,
    required String description,
    required List<String> availableBlocks,
    required List<String> solutionBlocks,
    required int sortOrder,
    bool isPublished = true,
  }) {
    return _adminSave(courseId, () async {
      await _repository.saveChallenge(
        id: id,
        courseId: courseId,
        lessonId: lessonId,
        title: title,
        description: description,
        availableBlocks: availableBlocks,
        solutionBlocks: solutionBlocks,
        sortOrder: sortOrder,
        isPublished: isPublished,
      );
    });
  }

  Future<bool> deleteChallenge(String id, String courseId) {
    return _adminSave(courseId, () async {
      await _repository.deleteChallenge(id);
    });
  }

  Future<bool> saveLearningSettings({
    required String courseId,
    required int focusDurationMinutes,
  }) {
    return _adminSave(courseId, () async {
      await _repository.saveLearningSettings(
        courseId: courseId,
        focusDurationMinutes: focusDurationMinutes,
      );
    });
  }

  Future<bool> _adminSave(
    String courseId,
    Future<void> Function() operation,
  ) async {
    if (_isDisposed || _isSaving) return false;
    if (_adminCourseId != null && _adminCourseId != courseId) return false;
    _adminCourseId = courseId;
    final requestId = ++_adminSaveRequestId;
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    var mutationConfirmed = false;
    try {
      await operation();
      mutationConfirmed = true;
      if (_isDisposed || requestId != _adminSaveRequestId) return true;
      await loadAdminContent(courseId);
      // A failed refresh stays visible without inviting a duplicate mutation.
      return true;
    } catch (error) {
      if (!_isDisposed && requestId == _adminSaveRequestId) {
        _errorMessage = _readError(error);
      }
      return mutationConfirmed;
    } finally {
      if (!_isDisposed && requestId == _adminSaveRequestId) {
        _isSaving = false;
        notifyListeners();
      }
    }
  }

  Future<void> load(String courseId) async {
    final requestId = ++_loadRequestId;
    if (_loadedCourseId != courseId) {
      _loadedCourseId = courseId;
      _content = null;
    }
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final content = await _repository.loadStudentCourse(courseId);
      if (requestId == _loadRequestId && !_isDisposed) _content = content;
    } catch (error) {
      if (requestId == _loadRequestId && !_isDisposed) {
        _errorMessage = _readError(error);
      }
    } finally {
      if (requestId == _loadRequestId && !_isDisposed) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  void clearChallengeResult() {
    _feedbackMessage = null;
    _lastAnswerCorrect = null;
    _generatedPython = null;
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> completeLesson(String lessonId, String courseId) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _repository.completeLesson(lessonId);
      await load(courseId);
      if (_errorMessage != null) return false;
      if (!_isDisposed &&
          !(_content?.lessons.any(
                (lesson) => lesson.id == lessonId && lesson.isCompleted,
              ) ??
              false)) {
        _errorMessage =
            'Progres belum dapat dikonfirmasi. Muat ulang materi untuk memeriksa.';
        return false;
      }
      return true;
    } catch (error) {
      _errorMessage = _readError(error);
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> submitChallenge({
    required String challengeId,
    required List<String> blocks,
    required String courseId,
  }) async {
    _isSaving = true;
    _errorMessage = null;
    _feedbackMessage = null;
    _lastAnswerCorrect = null;
    _generatedPython = null;
    notifyListeners();
    try {
      final result = await _repository.submitChallenge(
        challengeId: challengeId,
        blocks: blocks,
      );
      _lastAnswerCorrect = result['is_correct'] == true;
      _feedbackMessage = _lastAnswerCorrect!
          ? 'Benar! Susunan blok berhasil menyelesaikan tantangan.'
          : 'Belum tepat. Coba periksa kembali urutan blokmu.';
      _generatedPython = result['python_code']?.toString();
      if (_lastAnswerCorrect!) await load(courseId);
      return _lastAnswerCorrect!;
    } catch (error) {
      _errorMessage = _readError(error);
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  String _readError(Object error) =>
      operationErrorMessage(error, action: 'Memproses data');

  List<Map<String, dynamic>> _readRows(dynamic value) {
    if (value is! List) {
      throw Exception('Format data konten admin tidak valid.');
    }
    return value
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }
}
