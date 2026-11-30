import 'package:flutter/material.dart';

import '../../../../core/widgets/student_learning_ui.dart';
import '../../data/arena_quiz_repository.dart';
import '../widgets/arena_branding.dart';
import 'coming_soon_game_screen_factory.dart';
import 'arena_repository.dart';
import 'programming_mission_admin_screen.dart';
import 'database_mission_admin_screen.dart';
import 'uiux_mission_admin_screen.dart';

const _ink = Color(0xFF132958);
const _gold = Color(0xFFFFD66D);
const _background = Color(0xFFF3F6FC);
const _border = Color(0xFFE0E7F5);
const _muted = Color(0xFF66718A);

class ArenaAdminScreen extends StatelessWidget {
  const ArenaAdminScreen({
    super.key,
    this.repository,
    this.quizRepository,
    this.programmingRepository,
  });

  /// Legacy injection for programming or quiz callers. Prefer the typed fields.
  /// The SQL editor retains its existing direct database integration.
  final Object? repository;
  final ArenaQuizRepository? quizRepository;
  final ArenaRepository? programmingRepository;

  ArenaRepository? get _programmingRepository =>
      programmingRepository ??
      (repository is ArenaRepository ? repository as ArenaRepository : null);

  static const _categories = <_AdminArenaCategory>[
    _AdminArenaCategory(
      title: 'Programming Lab',
      description:
          'Kelola mission coding, level, board, block, dan XP mahasiswa.',
      icon: Icons.code_rounded,
      color: Color(0xFF2563EB),
      status: 'Aktif',
      available: true,
      type: _AdminArenaType.programming,
    ),
    _AdminArenaCategory(
      title: 'Database Detective',
      description:
          'Kelola kasus SQL, dataset sandbox, expected result, hint, dan XP.',
      icon: Icons.storage_rounded,
      color: Color(0xFF0F766E),
      status: 'Aktif',
      available: true,
      type: _AdminArenaType.database,
    ),
    _AdminArenaCategory(
      title: 'UI/UX Design Studio',
      description:
          'Kelola skenario antarmuka, usability, aksesibilitas, dan XP.',
      icon: Icons.palette_outlined,
      color: Color(0xFF9333EA),
      status: 'Aktif',
      available: true,
      type: _AdminArenaType.uiux,
    ),
    _AdminArenaCategory(
      title: 'System Analyst Lab',
      description:
          'Analisis kebutuhan, proses bisnis, BPMN, use case, dan solusi sistem.',
      icon: Icons.account_tree_outlined,
      color: Color(0xFFEA580C),
      status: 'COMING SOON',
      available: false,
      type: _AdminArenaType.analyst,
    ),
    _AdminArenaCategory(
      title: 'Cyber Defense Lab',
      description:
          'Investigasi phishing, access control, password security, dan incident response.',
      icon: Icons.security_rounded,
      color: Color(0xFFBE123C),
      status: 'COMING SOON',
      available: false,
      type: _AdminArenaType.security,
    ),
    _AdminArenaCategory(
      title: 'Data Insight Lab',
      description:
          'Bersihkan data, pilih visualisasi, analisis KPI, dan temukan insight bisnis.',
      icon: Icons.query_stats_rounded,
      color: Color(0xFF0891B2),
      status: 'COMING SOON',
      available: false,
      type: _AdminArenaType.analytics,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return StudentLearningTheme(
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          elevation: 0,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          foregroundColor: _ink,
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Arena Game',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
              ),
              Text(
                'Admin Management',
                style: TextStyle(fontSize: 10, color: _muted),
              ),
            ],
          ),
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, color: _border),
          ),
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 650;

            final columns = constraints.maxWidth >= 1050
                ? 3
                : constraints.maxWidth >= 650
                ? 2
                : 1;

            return ListView(
              padding: EdgeInsets.all(compact ? 16 : 24),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _hero(compact),
                        const SizedBox(height: 28),
                        const Text(
                          'Kelola arena belajar',
                          style: TextStyle(
                            color: _ink,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Pilih kategori untuk mengatur mission yang akan dimainkan mahasiswa.',
                          style: TextStyle(color: _muted, fontSize: 12),
                        ),
                        const SizedBox(height: 18),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _categories.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                crossAxisSpacing: 14,
                                mainAxisSpacing: 14,
                                mainAxisExtent:
                                    260 +
                                    (MediaQuery.textScalerOf(
                                                  context,
                                                ).scale(14) -
                                                14)
                                            .clamp(0, 28) *
                                        5,
                              ),
                          itemBuilder: (context, index) {
                            final category = _categories[index];

                            return _AdminCategoryCard(
                              category: category,
                              onTap: () {
                                _openCategory(context, category);
                              },
                            );
                          },
                        ),
                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _hero(bool compact) {
    return Container(
      padding: EdgeInsets.all(compact ? 22 : 30),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF152C62), Color(0xFF245B9E)],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.sports_esports_rounded,
                  color: _gold,
                  size: 40,
                ),
                const SizedBox(height: 13),
                const Text(
                  'Kelola Arena Game',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Buat dan kelola pengalaman belajar interaktif mahasiswa dari satu tempat.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _heroBadge(Icons.extension_rounded, 'Programming'),
                    _heroBadge(Icons.storage_rounded, 'Database'),
                    _heroBadge(Icons.analytics_rounded, 'UI/UX Design'),
                  ],
                ),
              ],
            ),
          ),
          if (!compact) ...[
            const SizedBox(width: 22),
            const ArenaMascot(categoryId: 'uiux', size: 145),
          ],
        ],
      ),
    );
  }

  Widget _heroBadge(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openCategory(BuildContext context, _AdminArenaCategory category) {
    switch (category.type) {
      case _AdminArenaType.programming:
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ProgrammingMissionAdminScreen(
              repository: _programmingRepository,
            ),
          ),
        );
        return;

      case _AdminArenaType.database:
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const DatabaseMissionAdminScreen()),
        );
        return;

      case _AdminArenaType.uiux:
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const UiUxMissionAdminScreen(),
          ),
        );
        return;

      case _AdminArenaType.analyst:
      case _AdminArenaType.security:
      case _AdminArenaType.analytics:
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => comingSoonGameScreen(category.type.name),
          ),
        );
        return;
    }
  }
}

class _AdminCategoryCard extends StatelessWidget {
  const _AdminCategoryCard({required this.category, required this.onTap});

  final _AdminArenaCategory category;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: ValueKey('admin-arena-${category.type.name}'),
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ArenaMascot(categoryId: category.type.name, size: 62),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: category.available
                          ? const Color(0xFF14835D).withValues(alpha: 0.08)
                          : _background,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      category.status,
                      style: TextStyle(
                        color: category.available
                            ? const Color(0xFF14835D)
                            : _muted,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              Text(
                category.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 7),
              Expanded(
                child: Text(
                  category.description,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 11,
                    height: 1.45,
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      !category.available
                          ? 'Lihat detail'
                          : category.type == _AdminArenaType.uiux
                          ? 'Kelola tantangan'
                          : 'Kelola misi',
                      style: TextStyle(
                        color: category.color,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: category.color,
                    size: 17,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _AdminArenaType {
  programming,
  database,
  uiux,
  analyst,
  security,
  analytics,
}

class _AdminArenaCategory {
  const _AdminArenaCategory({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.status,
    required this.available,
    required this.type,
  });

  final String title;
  final String description;

  final IconData icon;
  final Color color;

  final String status;
  final bool available;

  final _AdminArenaType type;
}
