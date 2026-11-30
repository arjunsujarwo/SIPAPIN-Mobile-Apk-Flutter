import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/errors/user_error_message.dart';

import '../../domain/models/user_profile.dart';

class AuthRepository {
  final SupabaseClient _client;

  AuthRepository(this._client);

  Future<UserProfile> signIn({
    required String nim,
    required String password,
  }) async {
    final normalizedNim = nim.trim();

    try {
      // 1. Cari akun berdasarkan NIM melalui Edge Function.
      final response = await _client.functions.invoke(
        'login-with-nim',
        body: {'nim': normalizedNim, 'password': password},
      );

      final data = response.data;

      if (response.status < 200 || response.status >= 300) {
        final message = data is Map && data['error'] != null
            ? data['error'].toString()
            : 'Login gagal. Periksa kembali NIM dan password.';

        throw AuthException(message);
      }

      if (data is! Map ||
          data['refresh_token'] is! String ||
          (data['refresh_token'] as String).isEmpty) {
        throw const AuthException(
          'Respons login tidak valid. Silakan coba kembali.',
        );
      }

      // 2. Pasang sesi Supabase ke aplikasi Flutter.
      await _client.auth.setSession(data['refresh_token'] as String);

      final user = _client.auth.currentUser;

      if (user == null) {
        throw const AuthException('Sesi login tidak berhasil dibuat.');
      }

      // 3. Ambil profil setelah autentikasi berhasil.
      final profileData = await _client
          .from('profiles')
          .select('id, nim, full_name, role, account_status, avatar_url, email')
          .eq('id', user.id)
          .maybeSingle();

      if (profileData == null) {
        await _client.auth.signOut();

        throw const AuthException(
          'Profil tidak ditemukan. Hubungi administrator.',
        );
      }

      final profile = UserProfile.fromMap(profileData);

      if (!profile.isActive) {
        await _client.auth.signOut();

        throw const AuthException('Akun tidak aktif. Hubungi administrator.');
      }

      if (profile.nim != normalizedNim) {
        await _client.auth.signOut();

        throw const AuthException('NIM tidak cocok dengan profil akun.');
      }

      return profile;
    } on AuthRetryableFetchException catch (error) {
      throw AuthException(userErrorMessage(error, action: 'Masuk'));
    } on AuthException catch (error) {
      if (error.code != null || error.statusCode != null) {
        throw AuthException(userErrorMessage(error, action: 'Masuk'));
      }
      rethrow;
    } on FunctionException catch (error) {
      if (error.status == 401) {
        throw const AuthException(
          'NIM atau kata sandi tidak sesuai. Periksa kembali dan coba lagi.',
        );
      }
      if (error.status == 403) {
        throw const AuthException(
          'Akun belum dapat digunakan. Hubungi administrator.',
        );
      }
      throw AuthException(userErrorMessage(error, action: 'Masuk'));
    } catch (error, stackTrace) {
      debugPrint('LOGIN ERROR: $error');
      debugPrint('LOGIN STACKTRACE: $stackTrace');

      throw AuthException(userErrorMessage(error, action: 'Masuk'));
    }
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }
}
