import 'package:flutter/foundation.dart';

import '../../../../core/errors/user_error_message.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/repositories/auth_repository.dart';
import '../../domain/models/user_profile.dart';

class AuthProvider extends ChangeNotifier {
  final AuthRepository _repository;

  AuthProvider(this._repository);

  UserProfile? _profile;
  bool _isLoading = false;
  String? _errorMessage;
  bool _isDisposed = false;
  bool _isSigningOut = false;
  int _authGeneration = 0;

  UserProfile? get profile => _profile;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isLoggedIn => _profile != null;
  bool get isAdmin => _profile?.isAdmin ?? false;

  Future<bool> signIn({required String nim, required String password}) async {
    if (_isDisposed || _isLoading || _isSigningOut) return false;
    final generation = ++_authGeneration;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final profile = await _repository.signIn(nim: nim, password: password);
      if (!_isCurrent(generation)) return false;
      _profile = profile;

      return true;
    } on AuthException catch (error) {
      if (_isCurrent(generation)) {
        _profile = null;
        _errorMessage = error.message;
      }
      return false;
    } catch (error) {
      if (_isCurrent(generation)) {
        _profile = null;
        _errorMessage = userErrorMessage(error, action: 'Masuk');
      }
      return false;
    } finally {
      if (_isCurrent(generation)) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> signOut() async {
    if (_isDisposed || _isSigningOut) return;
    final generation = ++_authGeneration;
    _isSigningOut = true;
    try {
      await _repository.signOut();
    } finally {
      if (_isCurrent(generation)) {
        _profile = null;
        _errorMessage = null;
        _isLoading = false;
        _isSigningOut = false;
        notifyListeners();
      }
    }
  }

  void clearError() {
    if (_isDisposed) return;
    _errorMessage = null;
    notifyListeners();
  }

  // Tambahkan fungsi ini untuk mengupdate state profil secara real-time
  void updateProfile(UserProfile newProfile) {
    if (_isDisposed) return;
    _profile = newProfile;
    notifyListeners();
  }

  bool _isCurrent(int generation) =>
      !_isDisposed && generation == _authGeneration;

  @override
  void dispose() {
    _isDisposed = true;
    _authGeneration++;
    super.dispose();
  }
}
