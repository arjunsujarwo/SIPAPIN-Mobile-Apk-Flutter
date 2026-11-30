import 'package:flutter/material.dart';

import '../../../../core/branding/app_brand.dart';
import '../../../../core/widgets/student_learning_ui.dart';

class ArenaMascot extends StatelessWidget {
  const ArenaMascot({required this.categoryId, this.size = 100, super.key});
  final String categoryId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final asset = switch (categoryId) {
      'programming' => AppBrand.programmingMascotAsset,
      'database' => AppBrand.studyMascotAsset,
      'uiux' => AppBrand.designMascotAsset,
      'analyst' => AppBrand.exploreMascotAsset,
      'security' => AppBrand.securityMascotAsset,
      'analytics' => AppBrand.analyticsMascotAsset,
      _ => AppBrand.mascotAsset,
    };
    return Image.asset(
      asset,
      cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(
        1,
        512,
      ),
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticLabel: 'Maskot SIPAPIN menemani arena ${arenaTitle(categoryId)}',
      errorBuilder: (_, _, _) => Image.asset(
        AppBrand.mascotAsset,
        width: size,
        height: size,
        fit: BoxFit.contain,
      ),
    );
  }
}

String arenaTitle(String id) => switch (id) {
  'programming' => 'Programming Lab',
  'database' => 'Database Detective',
  'uiux' => 'UI/UX Design',
  'analyst' => 'System Analyst',
  'security' => 'Cybersecurity',
  'analytics' => 'Data Analytics',
  _ => 'Arena Game',
};

class ArenaGuide extends StatelessWidget {
  const ArenaGuide({
    required this.categoryId,
    required this.title,
    required this.description,
    this.compact = false,
    super.key,
  });
  final String categoryId;
  final String title;
  final String description;
  final bool compact;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) {
      final small = compact || space.maxWidth < 560;
      const label = Text(
        'BELAJAR SAMBIL BERMAIN',
        style: TextStyle(
          color: StudentPalette.gold,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 1,
        ),
      );
      final text = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!small) ...[label, const SizedBox(height: 8)],
          Text(
            title,
            style: TextStyle(
              color: Colors.white,
              fontSize: small ? 22 : 29,
              height: 1.2,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: const TextStyle(
              color: Color(0xFFDCE6FF),
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      );
      return Container(
        padding: EdgeInsets.all(small ? 18 : 26),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [StudentPalette.navy, StudentPalette.blue],
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        child: small
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(child: label),
                      const SizedBox(width: 8),
                      ArenaMascot(categoryId: categoryId, size: 56),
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
                  ArenaMascot(categoryId: categoryId, size: 130),
                ],
              ),
      );
    },
  );
}
