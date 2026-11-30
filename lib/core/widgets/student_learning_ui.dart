import 'package:flutter/material.dart';

import '../branding/app_brand.dart';

abstract final class StudentPalette {
  static const navy = Color(0xFF152C62);
  static const blue = Color(0xFF315BB9);
  static const gold = Color(0xFFFFD66D);
  static const background = Color(0xFFF5F7FC);
  static const ink = Color(0xFF192C50);
  static const muted = Color(0xFF60708A);
}

/// Scoped to learning pages so the existing game arena keeps its own theme.
class StudentLearningTheme extends StatelessWidget {
  const StudentLearningTheme({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final scheme = ColorScheme.fromSeed(
      seedColor: StudentPalette.blue,
      primary: StudentPalette.blue,
      onPrimary: Colors.white,
      surface: Colors.white,
      onSurface: StudentPalette.ink,
      onSurfaceVariant: StudentPalette.muted,
    );
    return Theme(
      data: base.copyWith(
        colorScheme: scheme,
        scaffoldBackgroundColor: StudentPalette.background,
        textTheme: base.textTheme.apply(
          bodyColor: StudentPalette.ink,
          displayColor: StudentPalette.ink,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE2E8F3)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 17,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFD9E1F0)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFD9E1F0)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: StudentPalette.blue, width: 2),
          ),
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: StudentPalette.blue,
          linearTrackColor: Color(0xFFE8EDFA),
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
        chipTheme: base.chipTheme.copyWith(
          selectedColor: const Color(0xFFE5EDFF),
          backgroundColor: Colors.white,
          side: const BorderSide(color: Color(0xFFDBE3F2)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: StudentPalette.blue,
            foregroundColor: Colors.white,
            minimumSize: const Size(48, 46),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: base.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      child: ColoredBox(color: StudentPalette.background, child: child),
    );
  }
}

enum StudentMascotPose { welcome, study, explore }

class StudentMascot extends StatelessWidget {
  const StudentMascot({required this.pose, this.size = 160, super.key});
  final StudentMascotPose pose;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (asset, label) = switch (pose) {
      StudentMascotPose.welcome => (
        AppBrand.welcomeMascotAsset,
        'Maskot burung hantu SIPAPIN menyapa',
      ),
      StudentMascotPose.study => (
        AppBrand.studyMascotAsset,
        'Maskot burung hantu SIPAPIN membaca buku',
      ),
      StudentMascotPose.explore => (
        AppBrand.exploreMascotAsset,
        'Maskot burung hantu SIPAPIN menjelajah ilmu',
      ),
    };
    return Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticLabel: label,
      filterQuality: FilterQuality.medium,
    );
  }
}

class StudentHeroBanner extends StatelessWidget {
  const StudentHeroBanner({
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.mascot,
    this.action,
    this.trailing,
    super.key,
  });
  final String eyebrow;
  final String title;
  final String description;
  final StudentMascotPose mascot;
  final Widget? action;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 600;
      final stacked =
          compact || MediaQuery.textScalerOf(context).scale(16) > 23;
      final eyebrowLabel = Text(
        eyebrow,
        style: const TextStyle(
          color: StudentPalette.gold,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.5,
        ),
      );
      final text = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!stacked) ...[eyebrowLabel, const SizedBox(height: 12)],
          Text(
            title,
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 28 : 36,
              height: 1.14,
              letterSpacing: -0.8,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            description,
            style: const TextStyle(
              color: Color(0xFFDCE6FF),
              fontSize: 14,
              height: 1.6,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 20),
            FilledButtonTheme(
              data: FilledButtonThemeData(
                style: FilledButton.styleFrom(
                  backgroundColor: StudentPalette.gold,
                  foregroundColor: StudentPalette.navy,
                  minimumSize: const Size(48, 46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              child: action!,
            ),
          ],
          if (trailing != null) ...[const SizedBox(height: 14), trailing!],
        ],
      );
      final illustration = Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: compact ? 120 : 200,
            height: compact ? 120 : 200,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.08),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
          ),
          StudentMascot(pose: mascot, size: compact ? 145 : 230),
        ],
      );
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(compact ? 22 : 32),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [StudentPalette.navy, StudentPalette.blue],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: eyebrowLabel),
                      const SizedBox(width: 8),
                      StudentMascot(pose: mascot, size: 96),
                    ],
                  ),
                  const SizedBox(height: 8),
                  text,
                ],
              )
            : Row(
                children: [
                  Expanded(child: text),
                  const SizedBox(width: 12),
                  illustration,
                ],
              ),
      );
    },
  );
}

class StudentCourseVisual extends StatelessWidget {
  const StudentCourseVisual({
    required this.title,
    this.categoryName,
    this.thumbnailUrl,
    super.key,
  });
  final String title;
  final String? categoryName;
  final String? thumbnailUrl;

  @override
  Widget build(BuildContext context) {
    final text = '${categoryName ?? ''} $title'.toLowerCase();
    final (icon, color) = text.contains('data') || text.contains('sql')
        ? (Icons.storage_rounded, const Color(0xFF0D9488))
        : text.contains('desain') ||
              text.contains('design') ||
              text.contains('ui/ux')
        ? (Icons.palette_outlined, const Color(0xFF9333EA))
        : text.contains('sistem') || text.contains('analisis')
        ? (Icons.account_tree_outlined, const Color(0xFFEA580C))
        : (Icons.code_rounded, const Color(0xFF2563EB));
    final fallback = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [StudentPalette.navy, color],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: Icon(icon, color: Colors.white, size: 36),
        ),
      ),
    );
    if (thumbnailUrl?.isNotEmpty != true) return fallback;
    return Image.network(
      thumbnailUrl!,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
