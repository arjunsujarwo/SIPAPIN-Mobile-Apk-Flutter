import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/auth/data/repositories/auth_repository.dart';
import 'package:si_learning/features/auth/domain/models/user_profile.dart';
import 'package:si_learning/features/auth/presentation/providers/auth_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('AuthProvider', () {
    test('only one pending sign-in reaches the repository', () async {
      final repository = _FakeAuthRepository();
      final provider = AuthProvider(repository);
      addTearDown(provider.dispose);
      final loadingStates = <bool>[];
      provider.addListener(() => loadingStates.add(provider.isLoading));

      final first = provider.signIn(nim: '12345', password: 'password');
      final duplicate = await provider.signIn(
        nim: '12345',
        password: 'password',
      );

      expect(duplicate, isFalse);
      expect(repository.signInRequests, hasLength(1));
      expect(provider.isLoading, isTrue);

      repository.signInRequests.single.complete(_student);

      expect(await first, isTrue);
      expect(provider.profile, same(_student));
      expect(provider.isLoading, isFalse);
      expect(provider.errorMessage, isNull);
      expect(loadingStates, [true, false]);
    });

    test(
      'auth errors clear loading and allow a subsequent successful attempt',
      () async {
        final repository = _FakeAuthRepository();
        final provider = AuthProvider(repository);
        addTearDown(provider.dispose);
        final first = provider.signIn(nim: '12345', password: 'wrong');
        repository.signInRequests.single.completeError(
          const AuthException('NIM atau password tidak sesuai.'),
        );

        expect(await first, isFalse);
        expect(provider.errorMessage, 'NIM atau password tidak sesuai.');
        expect(provider.isLoading, isFalse);
        expect(provider.isLoggedIn, isFalse);

        final retry = provider.signIn(nim: '12345', password: 'password');
        expect(provider.errorMessage, isNull);
        repository.signInRequests.last.complete(_student);

        expect(await retry, isTrue);
        expect(provider.profile, same(_student));
        expect(provider.isLoading, isFalse);
      },
    );

    test(
      'unexpected failures expose a retry message and reset profile state',
      () async {
        final repository = _FakeAuthRepository();
        final provider = AuthProvider(repository);
        addTearDown(provider.dispose);
        provider.updateProfile(_student);

        final pending = provider.signIn(nim: '12345', password: 'password');
        repository.signInRequests.single.completeError(
          StateError('Network failed'),
        );

        expect(await pending, isFalse);
        expect(provider.profile, isNull);
        expect(provider.isLoading, isFalse);
        expect(
          provider.errorMessage,
          'Masuk belum berhasil. Coba lagi; jika masalah berlanjut, hubungi admin.',
        );
      },
    );

    test(
      'a pending sign-in stays silent and cannot assign a profile after disposal',
      () async {
        final repository = _FakeAuthRepository();
        final provider = AuthProvider(repository);
        var notifications = 0;
        provider.addListener(() => notifications++);
        final pending = provider.signIn(nim: '12345', password: 'password');
        provider.dispose();
        final beforeCompletion = notifications;

        repository.signInRequests.single.complete(_student);

        expect(await pending, isFalse);
        expect(notifications, beforeCompletion);
        expect(provider.profile, isNull);
        expect(provider.errorMessage, isNull);
        provider.clearError();
        provider.updateProfile(_student);
        expect(provider.profile, isNull);
        expect(
          await provider.signIn(nim: '12345', password: 'password'),
          isFalse,
        );
        expect(repository.signInRequests, hasLength(1));
      },
    );

    test(
      'sign-out invalidates a pending sign-in before its profile returns',
      () async {
        final repository = _FakeAuthRepository();
        final provider = AuthProvider(repository);
        addTearDown(provider.dispose);
        final pending = provider.signIn(nim: '12345', password: 'password');
        final signingOut = provider.signOut();

        expect(
          await provider.signIn(nim: '12345', password: 'password'),
          isFalse,
        );
        expect(repository.signInRequests, hasLength(1));
        repository.signOutRequests.single.complete();
        await signingOut;
        expect(provider.isLoading, isFalse);

        repository.signInRequests.single.complete(_student);

        expect(await pending, isFalse);
        expect(provider.profile, isNull);
        expect(provider.isLoggedIn, isFalse);
        expect(provider.errorMessage, isNull);
      },
    );

    test('a stale sign-in error cannot reappear after sign-out', () async {
      final repository = _FakeAuthRepository();
      final provider = AuthProvider(repository);
      addTearDown(provider.dispose);
      final pending = provider.signIn(nim: '12345', password: 'password');
      final signingOut = provider.signOut();
      repository.signOutRequests.single.complete();
      await signingOut;
      repository.signInRequests.single.completeError(
        const AuthException('Permintaan lama.'),
      );

      expect(await pending, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.isLoading, isFalse);
    });

    test(
      'sign-out clears local state even when the repository fails',
      () async {
        final repository = _FakeAuthRepository();
        final provider = AuthProvider(repository);
        addTearDown(provider.dispose);
        provider.updateProfile(_student);
        final signingOut = provider.signOut();
        expect(
          await provider.signIn(nim: '12345', password: 'password'),
          isFalse,
        );
        expect(repository.signInRequests, isEmpty);
        await provider.signOut();
        expect(repository.signOutRequests, hasLength(1));
        repository.signOutRequests.single.completeError(
          StateError('Sign-out failed'),
        );

        await expectLater(signingOut, throwsStateError);

        expect(provider.profile, isNull);
        expect(provider.errorMessage, isNull);
        expect(provider.isLoading, isFalse);
        final retry = provider.signIn(nim: '12345', password: 'password');
        repository.signInRequests.single.complete(_student);
        expect(await retry, isTrue);
      },
    );

    test(
      'pending sign-out does not notify or change profile after disposal',
      () async {
        final repository = _FakeAuthRepository();
        final provider = AuthProvider(repository);
        provider.updateProfile(_student);
        var notifications = 0;
        provider.addListener(() => notifications++);
        final signingOut = provider.signOut();
        provider.dispose();
        repository.signOutRequests.single.complete();
        await signingOut;

        expect(notifications, 0);
        expect(provider.profile, same(_student));
      },
    );
  });
}

const _student = UserProfile(
  id: 'student-1',
  nim: '12345',
  fullName: 'Mahasiswa SIPAPIN',
  role: 'user',
  accountStatus: 'active',
);

class _FakeAuthRepository implements AuthRepository {
  final signInRequests = <Completer<UserProfile>>[];
  final signOutRequests = <Completer<void>>[];

  @override
  Future<UserProfile> signIn({required String nim, required String password}) {
    final request = Completer<UserProfile>();
    signInRequests.add(request);
    return request.future;
  }

  @override
  Future<void> signOut() {
    final request = Completer<void>();
    signOutRequests.add(request);
    return request.future;
  }
}
