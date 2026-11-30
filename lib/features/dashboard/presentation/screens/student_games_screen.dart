import 'package:flutter/material.dart';

import '../../../../core/widgets/student_learning_ui.dart';
import '../../../games/data/arena_quiz_repository.dart';
import '../../../games/data/database_game_repository.dart';
import '../../../games/presentation/screens/arena_repository.dart';
import '../../../games/presentation/screens/arena_quiz_screen.dart';
import '../../../games/presentation/screens/programming_lab_screen.dart';
import '../../../games/presentation/screens/database_detective_screen.dart';
import '../../../games/presentation/widgets/arena_branding.dart';
import '../../../games/presentation/widgets/arena_dialog.dart';
import '../../../games/presentation/screens/uiux_studio_screen.dart';
import '../../../games/presentation/screens/coming_soon_game_screen_factory.dart';

class StudentGamesScreen extends StatelessWidget {
  const StudentGamesScreen({
    required this.onBrowseCourses,
    this.arenaRepository,
    this.quizRepository,
    this.databaseRepository,
    super.key,
  });
  final VoidCallback onBrowseCourses;
  final ArenaRepository? arenaRepository;
  final ArenaQuizRepository? quizRepository;
  final DatabaseGameRepository? databaseRepository;

  static const _categories = [
    (
      'programming',
      'Programming Lab',
      'Coding Adventure',
      'Susun blok kode dan antar karakter sampai tujuan.',
      Icons.code_rounded,
      Color(0xFF214E9B),
      'Susun kode',
    ),
    (
      'database',
      'Database',
      'SQL Detective',
      'Tulis query untuk memecahkan kasus data.',
      Icons.storage_rounded,
      Color(0xFF214E9B),
      'Tulis SQL',
    ),
    (
      'uiux',
      'UI/UX Design',
      'Design Studio',
      'Pilih desain yang paling membantu pengguna.',
      Icons.palette_outlined,
      Color(0xFF214E9B),
      'Tantangan skenario',
    ),
    (
      'analyst',
      'System Analyst',
      'System Analyst Lab',
      'Analisis kebutuhan, proses bisnis, BPMN, use case, dan solusi sistem.',
      Icons.account_tree_outlined,
      Color(0xFFEA580C),
      'COMING SOON',
    ),
    (
      'security',
      'Cybersecurity',
      'Cyber Defense Lab',
      'Investigasi phishing, access control, password security, dan incident response.',
      Icons.security_rounded,
      Color(0xFFDC2626),
      'COMING SOON',
    ),
    (
      'analytics',
      'Data Analytics',
      'Data Insight Lab',
      'Bersihkan data, pilih visualisasi, analisis KPI, dan temukan insight bisnis.',
      Icons.bar_chart_rounded,
      Color(0xFF0891B2),
      'COMING SOON',
    ),
  ];

  Future<void> _openCategory(BuildContext context, String id) async {
    final guide = switch (id) {
      'programming' => (
        'Programming Lab',
        [
          'Baca tujuan dan amati posisi karakter serta rintangan.',
          'Ketuk atau susun blok perintah sesuai jalur yang ingin ditempuh.',
          'Pilih Jalankan. Periksa hasil dan kode program, lalu perbaiki jika diperlukan.',
        ],
      ),
      'database' => (
        'Database Detective',
        [
          'Baca kasus dan periksa tabel yang tersedia.',
          'Tulis query SELECT sesuai permintaan misi; gunakan petunjuk jika diperlukan.',
          'Jalankan query dan periksa hasil serta status penyimpanan progres.',
        ],
      ),
      'uiux' => (
        'UI/UX Design',
        [
          'Pilih misi yang tersedia dan baca skenarionya.',
          'Ikuti instruksi misi untuk menemukan masalah atau menyusun solusi desain.',
          'Periksa hasil dan pelajari penjelasan untuk memperbaiki jawaban.',
        ],
      ),
      _ => null,
    };
    if (guide != null) {
      final start = await showArenaInstructions(
        context,
        category: id,
        title: guide.$1,
        steps: guide.$2,
      );
      if (!start || !context.mounted) return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => switch (id) {
          'programming' => ProgrammingLabScreen(repository: arenaRepository),

          'database' => DatabaseDetectiveScreen(repository: databaseRepository),

          'uiux' => const UiUxStudioScreen(),

          'analyst' || 'security' || 'analytics' => comingSoonGameScreen(id),

          _ => ArenaQuizScreen(category: id, repository: quizRepository),
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => StudentLearningTheme(
    child: LayoutBuilder(
      builder: (context, space) => ListView(
        key: const ValueKey('student-arena-list'),
        padding: EdgeInsets.all(space.maxWidth < 650 ? 16 : 24),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const ArenaGuide(
                    categoryId: 'arena',
                    title: 'Pilih petualanganmu!',
                    description:
                        'Pilih bidang, baca tujuan, lalu coba tantangannya. Kamu bisa bermain tanpa mengikuti kursus.',
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Kategori permainan',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: StudentPalette.navy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Belajar dari percobaanmu. Progres dan XP mengikuti hasil yang tersimpan.',
                    style: TextStyle(color: StudentPalette.muted, height: 1.5),
                  ),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, content) {
                      final columns = content.maxWidth >= 950
                          ? 3
                          : content.maxWidth >= 600
                          ? 2
                          : 1;
                      final width =
                          (content.maxWidth - (columns - 1) * 14) / columns;
                      return Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          for (final game in _categories)
                            SizedBox(
                              width: width,
                              child: Card(
                                margin: EdgeInsets.zero,
                                clipBehavior: Clip.antiAlias,
                                color: Colors.white,
                                elevation: 1,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(22),
                                  side: BorderSide(
                                    color: game.$7 == 'COMING SOON'
                                        ? const Color(0xFFE2E7F0)
                                        : const Color(0xFFDCE5F5),
                                  ),
                                ),
                                child: InkWell(
                                  key: ValueKey('arena-category-${game.$1}'),
                                  onTap: () => _openCategory(context, game.$1),
                                  child: Padding(
                                    padding: EdgeInsets.all(
                                      columns == 1 ? 14 : 18,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(12),
                                              decoration: BoxDecoration(
                                                color: game.$7 == 'COMING SOON'
                                                    ? const Color(0xFFF0F2F6)
                                                    : const Color(0xFFEAF0FC),
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                              ),
                                              child: Icon(
                                                game.$5,
                                                color: game.$7 == 'COMING SOON'
                                                    ? const Color(0xFF8390A5)
                                                    : const Color(0xFF214E9B),
                                                size: 26,
                                              ),
                                            ),
                                            const Spacer(),
                                            ArenaMascot(
                                              categoryId: game.$1,
                                              size: columns == 1 ? 56 : 80,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          game.$2,
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          game.$3,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: StudentPalette.muted,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          game.$4,
                                          style: const TextStyle(
                                            height: 1.5,
                                            fontSize: 13,
                                          ),
                                        ),
                                        SizedBox(height: columns == 1 ? 6 : 12),
                                        Text(
                                          game.$7 == 'COMING SOON'
                                              ? 'Segera hadir'
                                              : game.$7,
                                          style: TextStyle(
                                            color: game.$7 == 'COMING SOON'
                                                ? const Color(0xFF647089)
                                                : const Color(0xFF214E9B),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        if (game.$7 != 'COMING SOON')
                                          SizedBox(
                                            width: double.infinity,
                                            child: FilledButton.icon(
                                              style: FilledButton.styleFrom(
                                                backgroundColor: const Color(
                                                  0xFFFFC94A,
                                                ),
                                                foregroundColor:
                                                    StudentPalette.navy,
                                                minimumSize:
                                                    const Size.fromHeight(44),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                ),
                                              ),
                                              onPressed: () => _openCategory(
                                                context,
                                                game.$1,
                                              ),
                                              icon: const Icon(
                                                Icons.play_arrow_rounded,
                                              ),
                                              label: const Text('Main'),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: onBrowseCourses,
                    icon: const Icon(Icons.menu_book_outlined),
                    label: const Text('Jelajahi materi kursus'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
