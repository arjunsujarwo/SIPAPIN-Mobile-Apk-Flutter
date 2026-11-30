import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/branding/app_brand.dart';
import 'features/auth/data/repositories/auth_repository.dart';
import 'features/auth/presentation/providers/auth_provider.dart';
import 'features/auth/presentation/screens/login_screen.dart';
import 'features/auth/presentation/screens/startup_splash_screen.dart';
import 'features/users/data/repositories/student_repository.dart';
import 'features/users/presentation/providers/student_provider.dart';
import 'features/users/data/repositories/student_list_repository.dart';
import 'features/courses/data/repositories/course_repository.dart';
import 'features/courses/presentation/providers/course_provider.dart';
import 'features/courses/data/repositories/course_learning_repository.dart';
import 'features/courses/presentation/providers/course_learning_provider.dart';
import 'features/dashboard/data/repositories/student_learning_repository.dart';
import 'features/dashboard/data/repositories/admin_dashboard_repository.dart';
import 'features/dashboard/presentation/providers/student_learning_provider.dart';

class SiLearningApp extends StatelessWidget {
  const SiLearningApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider(AuthRepository(Supabase.instance.client)),
        ),
        Provider(
          create: (_) =>
              AdminDashboardRepository(client: Supabase.instance.client),
        ),
        ChangeNotifierProvider(
          create: (_) => StudentProvider(
            StudentRepository(Supabase.instance.client),
            StudentListRepository(Supabase.instance.client),
          ),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              CourseProvider(CourseRepository(Supabase.instance.client)),
        ),
        ChangeNotifierProvider(
          create: (_) => CourseLearningProvider(
            CourseLearningRepository(Supabase.instance.client),
          ),
        ),
        ChangeNotifierProxyProvider<AuthProvider, StudentLearningProvider>(
          lazy: false,
          create: (_) => StudentLearningProvider(
            StudentLearningRepository(Supabase.instance.client),
          ),
          update: (_, auth, learning) {
            final provider = learning!;
            final profile = auth.profile;
            final id = profile?.id?.trim() ?? '';
            final nim = profile?.nim.trim() ?? '';
            provider.setAccountScope(
              profile == null
                  ? null
                  : id.isNotEmpty
                  ? 'id:$id'
                  : nim.isNotEmpty
                  ? 'nim:$nim'
                  : null,
            );
            return provider;
          },
        ),
      ],
      child: MaterialApp(
        title: AppBrand.fullName,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF176B5B),
            brightness: Brightness.light,
          ),
          scaffoldBackgroundColor: const Color(0xFFF4F6F2),
          cardTheme: CardThemeData(
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: Color(0xFFE7EBE5)),
            ),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: Color(0xFF176B5B),
                width: 1.5,
              ),
            ),
          ),
        ),
        home: const StartupSplashScreen(destination: LoginScreen()),
      ),
    );
  }
}
