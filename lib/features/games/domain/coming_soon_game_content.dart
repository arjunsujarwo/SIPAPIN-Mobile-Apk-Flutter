import 'package:flutter/material.dart';

import '../presentation/screens/arena_game_coming_soon_screen.dart';

const systemAnalystFeatures = [
  ComingSoonFeature(
    title: 'Requirement Detective',
    description:
        'Baca keluhan dan kebutuhan pengguna, lalu bedakan functional requirement, non-functional requirement, dan kebutuhan yang tidak relevan.',
    icon: Icons.manage_search_rounded,
  ),
  ComingSoonFeature(
    title: 'BPMN Process Builder',
    description:
        'Susun Start Event, Activity, Gateway, dan End Event untuk membangun proses bisnis yang benar.',
    icon: Icons.account_tree_rounded,
  ),
  ComingSoonFeature(
    title: 'Use Case Architect',
    description:
        'Hubungkan actor dengan use case dan tentukan hubungan include atau extend.',
    icon: Icons.hub_outlined,
  ),
  ComingSoonFeature(
    title: 'Requirement Priority',
    description:
        'Analisis kebutuhan stakeholder dan tentukan prioritas menggunakan pendekatan Must, Should, Could, dan Won’t.',
    icon: Icons.low_priority_rounded,
  ),
  ComingSoonFeature(
    title: 'System Analyst Case',
    description:
        'Final challenge berupa studi kasus sistem dari identifikasi masalah, requirement, proses bisnis hingga rekomendasi solusi.',
    icon: Icons.workspace_premium_rounded,
  ),
];

const cybersecurityFeatures = [
  ComingSoonFeature(
    title: 'Phishing Detective',
    description:
        'Periksa email, link, pengirim, dan isi pesan untuk menemukan indikator phishing.',
    icon: Icons.mark_email_unread_outlined,
  ),
  ComingSoonFeature(
    title: 'Password Security Lab',
    description:
        'Analisis kekuatan password dan tentukan kebijakan autentikasi yang lebih aman.',
    icon: Icons.password_rounded,
  ),
  ComingSoonFeature(
    title: 'Access Control Challenge',
    description:
        'Tentukan hak akses user berdasarkan role dan prinsip least privilege.',
    icon: Icons.admin_panel_settings_outlined,
  ),
  ComingSoonFeature(
    title: 'Incident Response',
    description:
        'Susun langkah respons insiden mulai dari identifikasi, containment, recovery, hingga evaluasi.',
    icon: Icons.emergency_outlined,
  ),
  ComingSoonFeature(
    title: 'Security Operation Case',
    description:
        'Final challenge untuk menganalisis beberapa indikator ancaman dan menentukan tindakan defensif yang tepat.',
    icon: Icons.shield_outlined,
  ),
];

const dataAnalyticsFeatures = [
  ComingSoonFeature(
    title: 'Data Cleaning Lab',
    description:
        'Temukan missing value, duplicate, format tidak konsisten, dan data yang perlu diperbaiki.',
    icon: Icons.cleaning_services_outlined,
  ),
  ComingSoonFeature(
    title: 'Chart Detective',
    description:
        'Pilih visualisasi yang paling sesuai dengan tujuan analisis dan jenis data.',
    icon: Icons.bar_chart_rounded,
  ),
  ComingSoonFeature(
    title: 'KPI Builder',
    description:
        'Tentukan KPI penting berdasarkan dataset dan kebutuhan bisnis yang diberikan.',
    icon: Icons.speed_rounded,
  ),
  ComingSoonFeature(
    title: 'Insight Investigator',
    description:
        'Baca pola pada dataset dan dashboard untuk menemukan insight yang benar-benar berguna.',
    icon: Icons.analytics_outlined,
  ),
  ComingSoonFeature(
    title: 'Business Analytics Case',
    description:
        'Final challenge dari membersihkan data, memilih visualisasi, menemukan insight, hingga memberikan rekomendasi bisnis.',
    icon: Icons.workspace_premium_outlined,
  ),
];
