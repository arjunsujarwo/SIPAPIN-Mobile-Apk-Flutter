import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../data/repositories/admin_dashboard_repository.dart';
import 'admin_dashboard_screen.dart';
import 'student_navigation_shell.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({this.adminRepository, super.key});

  final AdminDashboardRepository? adminRepository;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final profile = auth.profile;

    if (profile == null) {
      return const LoginScreen();
    }

    final isAdmin = profile.isAdmin;

    if (!isAdmin) {
      return StudentNavigationShell(profile: profile);
    }

    return AdminDashboardScreen(
      key: ValueKey(profile.id ?? profile.nim),
      profile: profile,
      repository: adminRepository ?? context.read<AdminDashboardRepository?>(),
    );
  }
}
