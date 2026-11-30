import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:si_learning/features/auth/data/repositories/auth_repository.dart';
import 'package:si_learning/features/auth/domain/models/user_profile.dart';
import 'package:si_learning/features/auth/presentation/providers/auth_provider.dart';
import 'package:si_learning/features/auth/presentation/screens/login_screen.dart';
import 'package:si_learning/features/dashboard/data/repositories/admin_dashboard_repository.dart';
import 'package:si_learning/features/dashboard/domain/models/admin_dashboard_data.dart';
import 'package:si_learning/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _rememberedNimKey = 'sipapin.remembered_nim';
const _nim = '23111013';
const _password = 'SandiUji!234';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'feature tabs change the introduction without submitting credentials',
    (tester) async {
      final repository = await _mount(tester);
      final descriptions = <String>{};
      for (var index = 0; index < 3; index++) {
        await _tap(tester, 'login-intro-tab-$index');
        final description = find
            .descendant(
              of: _key('login-intro-description'),
              matching: find.byType(Text),
              matchRoot: true,
            )
            .evaluate()
            .map((element) => (element.widget as Text).data ?? '')
            .join(' ');
        expect(description, isNotEmpty);
        descriptions.add(description);
      }
      expect(descriptions, hasLength(3));
      expect(repository.attempts, isEmpty);
      expect(find.byKey(const ValueKey('login-mascot')), findsOneWidget);
      final mascot = tester.widget<Image>(
        find
            .descendant(
              of: find.byKey(const ValueKey('login-mascot')),
              matching: find.byType(Image),
              matchRoot: true,
            )
            .first,
      );
      var image = mascot.image;
      if (image is ResizeImage) image = image.imageProvider;
      expect(image, isA<AssetImage>());
      expect(
        (image as AssetImage).assetName,
        'assets/images/sipapin_mascot.png',
      );
    },
  );

  testWidgets(
    'mascot greetings change when tapped without submitting credentials',
    (tester) async {
      final repository = await _mount(tester);
      expect(
        find.text('Hai, teman SI! Ide hebatmu dimulai dari sini.'),
        findsNothing,
      );
      await _tap(tester, 'login-mascot');
      expect(
        find.text('Hai, teman SI! Ide hebatmu dimulai dari sini.'),
        findsOneWidget,
      );
      await _tap(tester, 'login-mascot');
      expect(
        find.text('Hai, teman SI! Ide hebatmu dimulai dari sini.'),
        findsNothing,
      );
      expect(
        find.text('Belajar sedikit demi sedikit, berkembang setiap hari.'),
        findsOneWidget,
      );
      expect(repository.attempts, isEmpty);
    },
  );

  testWidgets(
    'login help explains administrator managed accounts and can be dismissed',
    (tester) async {
      final repository = await _mount(tester);
      await _tap(tester, 'login-help');
      expect(find.text('Bantuan masuk'), findsOneWidget);
      expect(find.textContaining('administrator kampus'), findsOneWidget);
      expect(find.textContaining('lupa password'), findsOneWidget);
      expect(find.textContaining('hanya menyimpan NIM'), findsOneWidget);
      expect(repository.attempts, isEmpty);

      await tester.tap(find.widgetWithText(FilledButton, 'Mengerti'));
      await tester.pumpAndSettle();
      expect(find.text('Bantuan masuk'), findsNothing);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(repository.attempts, isEmpty);
    },
  );

  testWidgets('registration opens WhatsApp for a user account', (tester) async {
    Uri? openedUri;
    final repository = await _mount(
      tester,
      size: const Size(320, 720),
      textScale: 1.3,
      launchRegistrationUrl: (uri) async {
        openedUri = uri;
        return true;
      },
    );
    await _tap(tester, 'login-register-whatsapp');
    expect(openedUri?.host, 'wa.me');
    expect(openedUri?.path, '/6288975607406');
    expect(
      openedUri?.queryParameters['text'],
      'Halo, saya ingin mendaftar akun pengguna SIPAPIN.',
    );
    expect(repository.attempts, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('registration failure shows a useful contact number', (
    tester,
  ) async {
    await _mount(tester, launchRegistrationUrl: (_) async => false);
    await _tap(tester, 'login-register-whatsapp');
    expect(find.textContaining('0889 7560 7406'), findsOneWidget);
    expect(find.textContaining('Periksa koneksi'), findsOneWidget);
  });

  testWidgets(
    'validates NIM and password before making an authentication request',
    (tester) async {
      final repository = await _mount(tester);
      await _tap(tester, 'login-submit');
      expect(_fieldState(tester, 'login-nim').hasError, isTrue);
      expect(_fieldState(tester, 'login-password').hasError, isTrue);
      expect(repository.attempts, isEmpty);

      await tester.enterText(_key('login-nim'), '12');
      await tester.enterText(_key('login-password'), _password);
      await _tap(tester, 'login-submit');
      expect(_fieldState(tester, 'login-nim').hasError, isTrue);
      expect(repository.attempts, isEmpty);
    },
  );

  testWidgets(
    'password visibility can be toggled while preserving typed content',
    (tester) async {
      await _mount(tester);
      await tester.enterText(_key('login-password'), _password);
      expect(_textField(tester, 'login-password').obscureText, isTrue);
      await _tap(tester, 'login-password-visibility');
      expect(_textField(tester, 'login-password').obscureText, isFalse);
      expect(_textField(tester, 'login-password').controller!.text, _password);
      await _tap(tester, 'login-password-visibility');
      expect(_textField(tester, 'login-password').obscureText, isTrue);
      expect(_textField(tester, 'login-password').controller!.text, _password);
    },
  );

  testWidgets(
    'restores only the remembered NIM and removes it when unchecked',
    (tester) async {
      SharedPreferences.setMockInitialValues({_rememberedNimKey: _nim});
      await _mount(tester);
      expect(_textField(tester, 'login-nim').controller!.text, _nim);
      expect(_textField(tester, 'login-password').controller!.text, isEmpty);
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);

      await _setRememberNim(tester, false);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString(_rememberedNimKey), isNull);
      expect(_textField(tester, 'login-nim').controller!.text, _nim);
    },
  );

  testWidgets(
    'successful authentication remembers only NIM and opens the real dashboard',
    (tester) async {
      final repository = _FakeAuthRepository()..profile = _admin;
      await _mount(tester, repository: repository);
      await _fillCredentials(tester, nim: ' $_nim ');
      await _setRememberNim(tester, true);
      await _tap(tester, 'login-submit');

      expect(repository.attempts, [(nim: _nim, password: _password)]);
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(find.text('Dashboard admin'), findsOneWidget);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString(_rememberedNimKey), _nim);
      expect(preferences.getKeys(), {_rememberedNimKey});
      expect(
        preferences.getKeys().any((key) => key.contains('password')),
        isFalse,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'an unchecked choice stays cleared after successful authentication',
    (tester) async {
      SharedPreferences.setMockInitialValues({_rememberedNimKey: 'old-nim'});
      await _mount(tester, repository: _FakeAuthRepository()..profile = _admin);
      await _setRememberNim(tester, false);
      await _fillCredentials(tester);
      await _tap(tester, 'login-submit');

      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString(_rememberedNimKey), isNull);
      expect(preferences.getKeys(), isEmpty);
      expect(find.byType(DashboardScreen), findsOneWidget);
    },
  );

  testWidgets(
    'a failed login shows the server error and retains inputs without saving preferences',
    (tester) async {
      final repository = await _mount(tester);
      await _fillCredentials(tester, password: '  sandi dengan spasi  ');
      await _setRememberNim(tester, true);
      await _tap(tester, 'login-submit');

      expect(repository.attempts.single.password, '  sandi dengan spasi  ');
      expect(find.text(_FakeAuthRepository.failureMessage), findsWidgets);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(_textField(tester, 'login-nim').controller!.text, _nim);
      expect(
        _textField(tester, 'login-password').controller!.text,
        '  sandi dengan spasi  ',
      );
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
      expect(
        tester.widget<FilledButton>(_key('login-submit')).onPressed,
        isNotNull,
      );
    },
  );

  testWidgets(
    'pending login blocks repeated keyboard submissions and shows loading',
    (tester) async {
      final pending = Completer<UserProfile>();
      final repository = _FakeAuthRepository()..pending = pending;
      await _mount(tester, repository: repository);
      await _fillCredentials(tester);
      final submitFromKeyboard = _textField(
        tester,
        'login-password',
      ).onSubmitted!;

      submitFromKeyboard(_password);
      await tester.pump();
      expect(repository.attempts, hasLength(1));
      expect(
        tester.widget<FilledButton>(_key('login-submit')).onPressed,
        isNull,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(tester.widget<TextButton>(_key('login-help')).onPressed, isNull);
      submitFromKeyboard(_password);
      await tester.pump();
      expect(repository.attempts, hasLength(1));
      expect(find.text(_FakeAuthRepository.failureMessage), findsNothing);

      pending.completeError(
        const AuthException(_FakeAuthRepository.failureMessage),
      );
      await tester.pumpAndSettle();
      expect(repository.attempts, hasLength(1));
      expect(find.text(_FakeAuthRepository.failureMessage), findsWidgets);
      expect(
        tester.widget<FilledButton>(_key('login-submit')).onPressed,
        isNotNull,
      );
    },
  );

  for (final size in [const Size(1280, 900), const Size(1024, 600)]) {
    testWidgets('login fits desktop $size without layout errors', (
      tester,
    ) async {
      await _mount(tester, size: size);
      expect(_key('login-mascot'), findsOneWidget);
      expect(_key('login-nim'), findsOneWidget);
      expect(_key('login-password'), findsOneWidget);
      await _tap(tester, 'login-intro-tab-2');
      await _tap(tester, 'login-submit');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'narrow login with larger text remains usable above the keyboard',
    (tester) async {
      await _mount(tester, size: const Size(320, 720), textScale: 1.3);
      expect(tester.takeException(), isNull);
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await tester.enterText(_key('login-nim'), _nim);
      await tester.enterText(_key('login-password'), _password);
      await tester.pumpAndSettle();
      await _tap(tester, 'login-submit');
      expect(find.text(_FakeAuthRepository.failureMessage), findsWidgets);
      expect(_textField(tester, 'login-password').controller!.text, _password);
      expect(tester.takeException(), isNull);
    },
  );
}

Finder _key(String key) => find.byKey(ValueKey(key));

FormFieldState<String> _fieldState(WidgetTester tester, String key) =>
    tester.state<FormFieldState<String>>(_key(key));

TextField _textField(WidgetTester tester, String key) =>
    tester.widget<TextField>(
      find.descendant(of: _key(key), matching: find.byType(TextField)),
    );

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = _key(key);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _setRememberNim(WidgetTester tester, bool value) async {
  if (tester.widget<Checkbox>(find.byType(Checkbox)).value != value) {
    await _tap(tester, 'login-remember-nim');
  }
}

Future<void> _fillCredentials(
  WidgetTester tester, {
  String nim = _nim,
  String password = _password,
}) async {
  await tester.enterText(_key('login-nim'), nim);
  await tester.enterText(_key('login-password'), password);
}

Future<_FakeAuthRepository> _mount(
  WidgetTester tester, {
  _FakeAuthRepository? repository,
  Future<bool> Function(Uri)? launchRegistrationUrl,
  Size size = const Size(1280, 900),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final authRepository = repository ?? _FakeAuthRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider(authRepository)),
        Provider<AdminDashboardRepository>(
          create: (_) => _FakeDashboardRepository(),
        ),
      ],
      child: MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176B5B)),
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: LoginScreen(launchRegistrationUrl: launchRegistrationUrl),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return authRepository;
}

const _admin = UserProfile(
  id: 'admin-1',
  nim: _nim,
  fullName: 'Admin Kampus',
  role: 'admin',
  accountStatus: 'active',
);

class _FakeAuthRepository implements AuthRepository {
  static const failureMessage = 'NIM atau kata sandi tidak cocok.';
  final attempts = <({String nim, String password})>[];
  UserProfile? profile;
  Completer<UserProfile>? pending;

  @override
  Future<UserProfile> signIn({
    required String nim,
    required String password,
  }) async {
    attempts.add((nim: nim, password: password));
    if (pending != null) return pending!.future;
    if (profile != null) return profile!;
    throw const AuthException(failureMessage);
  }

  @override
  Future<void> signOut() async {}
}

class _FakeDashboardRepository implements AdminDashboardRepository {
  @override
  Future<AdminDashboardData> loadDashboard() async => AdminDashboardData(
    totalUsers: 1,
    totalCourses: 0,
    publishedCourses: 0,
    draftCourses: 0,
    totalCategories: 0,
    loadedAt: DateTime(2026, 11, 4),
  );
}
