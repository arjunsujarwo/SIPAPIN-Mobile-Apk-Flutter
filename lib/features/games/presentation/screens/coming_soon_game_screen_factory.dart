import 'package:flutter/material.dart';

import '../../domain/coming_soon_game_content.dart';
import 'arena_game_coming_soon_screen.dart';

/// Creates the same preview for students and administrators.
Widget comingSoonGameScreen(String id) => switch (id) {
  'analyst' => const ArenaGameComingSoonScreen(
    title: 'System Analyst Lab',
    subtitle: 'Analyze • Model • Design',
    description:
        'Belajar menjadi System Analyst melalui simulasi requirement, proses bisnis, UML, dan studi kasus sistem.',
    icon: Icons.account_tree_rounded,
    features: systemAnalystFeatures,
  ),

  'security' => const ArenaGameComingSoonScreen(
    title: 'Cyber Defense Lab',
    subtitle: 'Detect • Protect • Respond',
    description:
        'Pelajari keamanan sistem melalui investigasi ancaman dan simulasi defensive security.',
    icon: Icons.shield_rounded,
    features: cybersecurityFeatures,
  ),

  'analytics' => const ArenaGameComingSoonScreen(
    title: 'Data Insight Lab',
    subtitle: 'Clean • Analyze • Discover',
    description:
        'Pelajari analisis data melalui simulasi data cleaning, visualisasi, KPI, dan pencarian insight.',
    icon: Icons.analytics_rounded,
    features: dataAnalyticsFeatures,
  ),

  _ => throw ArgumentError.value(id, 'id', 'Unknown coming soon arena'),
};
