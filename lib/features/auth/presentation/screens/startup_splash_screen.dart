import 'package:flutter/material.dart';

import '../../../../core/branding/app_brand.dart';
import '../../../../core/widgets/student_learning_ui.dart';

/// Displays the team illustration briefly before opening the destination.
class StartupSplashScreen extends StatefulWidget {
  const StartupSplashScreen({
    required this.destination,
    this.autoAdvanceAfter = const Duration(seconds: 4),
    super.key,
  });

  final Widget destination;
  final Duration autoAdvanceAfter;

  @override
  State<StartupSplashScreen> createState() => _StartupSplashScreenState();
}

class _StartupSplashScreenState extends State<StartupSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _countdown;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _countdown =
        AnimationController(
          vsync: this,
          duration: widget.autoAdvanceAfter,
          animationBehavior: AnimationBehavior.preserve,
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() => _finished = true);
          }
        });
    _countdown.forward();
  }

  @override
  void dispose() {
    _countdown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 220),
      child: _finished
          ? widget.destination
          : Scaffold(
              key: const ValueKey('startup-intro'),
              backgroundColor: const Color(0xFFF7F9FD),
              body: SafeArea(
                child: LayoutBuilder(
                  builder: (context, space) {
                    final portrait =
                        space.maxWidth < 700 &&
                        space.maxHeight > space.maxWidth;
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: 850,
                                  maxHeight: space.maxHeight * .65,
                                ),
                                child: Semantics(
                                  image: true,
                                  label:
                                      'Ilustrasi lima anggota tim SIPAPIN belajar bersama.',
                                  child: Image.asset(
                                    AppBrand.splashTeamAsset,
                                    key: ValueKey(
                                      portrait
                                          ? 'splash-mobile-art'
                                          : 'splash-desktop-art',
                                    ),
                                    fit: BoxFit.contain,
                                    excludeFromSemantics: true,
                                    errorBuilder: (context, _, _) =>
                                        const StudentMascot(
                                          pose: StudentMascotPose.welcome,
                                        ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            const SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                                color: StudentPalette.navy,
                                semanticsLabel: 'Memuat aplikasi',
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
    );
  }
}
