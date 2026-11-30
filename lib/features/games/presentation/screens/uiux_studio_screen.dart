import 'package:flutter/material.dart';

import '../../../../core/errors/user_error_message.dart';

import '../../../../core/branding/app_brand.dart';
import '../../../../core/widgets/student_learning_ui.dart';
import '../../data/uiux_game_repository.dart';
import '../../domain/uiux_game_engine.dart';
import '../../domain/uiux_game_models.dart';
import '../../domain/uiux_progression.dart';
import 'uiux_component_builder_screen.dart';
import 'uiux_accessibility_screen.dart';
import 'uiux_user_flow_screen.dart';
import 'uiux_case_study_screen.dart';
import '../widgets/arena_dialog.dart';

class UiUxStudioScreen extends StatefulWidget {
  const UiUxStudioScreen({super.key, this.repository});

  final UiUxGameRepository? repository;

  @override
  State<UiUxStudioScreen> createState() => _UiUxStudioScreenState();
}

class _UiUxStudioScreenState extends State<UiUxStudioScreen> {
  late final UiUxGameRepository _repository =
      widget.repository ?? UiUxGameRepository();

  late Future<_StudioData> _future = _load();

  Future<_StudioData> _load() async {
    final results = await Future.wait([
      _repository.getPublishedMissions(),
      _repository.getProgress(),
    ]);

    return _StudioData(
      missions: results[0] as List<UiUxMission>,
      progress: results[1] as List<UiUxPlayerProgress>,
    );
  }

  void _refresh() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _openMission(UiUxMission mission) async {
    {
      final instruction = switch (mission.gameType) {
        'component_builder' =>
          'Pilih komponen yang dibutuhkan dan susun urutannya pada kanvas.',
        'accessibility_audit' =>
          'Periksa setiap tugas, lalu atur pilihan atau penggeser sesuai kebutuhan aksesibilitas.',
        'user_flow_builder' =>
          'Pilih langkah dan susun alur pengguna dari awal hingga tujuan.',
        'ux_case_study' =>
          'Baca setiap tahap kasus dan pilih jawaban sebelum melanjutkan.',
        _ => 'Ketuk bagian desain yang bermasalah, lalu atur prioritas temuan.',
      };
      final start = await showArenaInstructions(
        context,
        category: 'uiux',
        title: mission.title,
        steps: [
          'Baca skenario dan tujuan misi dengan teliti.',
          instruction,
          'Periksa hasil dan baca penjelasan untuk memahami perbaikannya.',
        ],
      );
      if (!start || !mounted) return;
    }
    final Widget screen;

    switch (mission.gameType) {
      case 'component_builder':
        screen = UiUxComponentBuilderScreen(
          mission: mission,
          repository: _repository,
        );
        break;

      case 'accessibility_audit':
        screen = UiUxAccessibilityScreen(
          mission: mission,
          repository: _repository,
        );
        break;

      case 'user_flow_builder':
        screen = UiUxUserFlowScreen(mission: mission, repository: _repository);
        break;

      case 'ux_case_study':
        screen = UiUxCaseStudyScreen(mission: mission, repository: _repository);
        break;

      case 'visual_hotspot':
      case 'design_review':
      default:
        screen = _UiUxMissionScreen(mission: mission, repository: _repository);
    }

    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));

    if (mounted) {
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StudentLearningTheme(
      child: Scaffold(
        backgroundColor: _UiUxColors.background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          title: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.design_services_rounded, color: _UiUxColors.blue),
              SizedBox(width: 10),
              Text(
                'UI/UX Design Studio',
                style: TextStyle(
                  color: _UiUxColors.navy,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
        body: FutureBuilder<_StudioData>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const _StudioLoading();
            }

            if (snapshot.hasError) {
              return _StudioError(
                error: userErrorMessage(
                  snapshot.error!,
                  action: 'Memuat arena',
                ),
                onRetry: _refresh,
              );
            }

            final data = snapshot.data!;

            return RefreshIndicator(
              onRefresh: () async {
                _refresh();
                await _future;
              },
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 700;

                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.all(compact ? 16 : 26),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1080),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _StudioHero(
                                compact: compact,
                                completed: data.completedCount,
                                total: data.missions.length,
                              ),

                              const SizedBox(height: 24),

                              const _HowToPlayCard(),

                              const SizedBox(height: 28),

                              _MissionSectionHeader(
                                completed: data.completedCount,
                                total: data.missions.length,
                              ),

                              const SizedBox(height: 16),

                              if (data.missions.isEmpty)
                                const _EmptyMissionCard()
                              else
                                _ChapterMissionList(
                                  data: data,
                                  onOpen: _openMission,
                                ),

                              const SizedBox(height: 32),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

// ============================================================
// STUDIO LANDING
// ============================================================

class _StudioHero extends StatelessWidget {
  const _StudioHero({
    required this.compact,
    required this.completed,
    required this.total,
  });

  final bool compact;
  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: _UiUxColors.gold,
            borderRadius: BorderRadius.circular(30),
          ),
          child: const Text(
            'DESIGN ARENA',
            style: TextStyle(
              color: _UiUxColors.navy,
              fontSize: 10,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),

        const SizedBox(height: 14),

        Text(
          'Belajar UI/UX dengan\nmenjadi Design Reviewer.',
          style: TextStyle(
            color: Colors.white,
            fontSize: compact ? 25 : 34,
            height: 1.12,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.7,
          ),
        ),

        const SizedBox(height: 12),

        const Text(
          'Temukan masalah pada desain, tentukan prioritas '
          'perbaikannya, dan tingkatkan kemampuan berpikir '
          'seperti seorang UI/UX Designer.',
          style: TextStyle(
            color: Color(0xFFDCE6FF),
            fontSize: 13,
            height: 1.55,
          ),
        ),

        const SizedBox(height: 18),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _HeroChip(icon: Icons.touch_app_rounded, text: 'Audit interaktif'),
            _HeroChip(
              icon: Icons.drag_indicator_rounded,
              text: 'Susun prioritas',
            ),
            _HeroChip(icon: Icons.bolt_rounded, text: 'Dapatkan XP'),
          ],
        ),

        if (total > 0) ...[
          const SizedBox(height: 18),

          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : completed / total,
                    minHeight: 8,
                    backgroundColor: Colors.white24,
                    color: _UiUxColors.gold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$completed/$total selesai',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ],
    );

    return Container(
      padding: EdgeInsets.fromLTRB(
        compact ? 20 : 30,
        compact ? 22 : 26,
        compact ? 12 : 22,
        compact ? 8 : 16,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_UiUxColors.navy, _UiUxColors.blue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22152C62),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: compact
          ? Column(
              children: [
                content,
                const SizedBox(height: 6),
                const Align(
                  alignment: Alignment.centerRight,
                  child: _MascotMentor(pose: _MascotPose.welcome, width: 145),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(flex: 6, child: content),
                const SizedBox(width: 24),
                const Expanded(
                  flex: 3,
                  child: _MascotMentor(pose: _MascotPose.welcome, width: 210),
                ),
              ],
            ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: _UiUxColors.gold),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _HowToPlayCard extends StatelessWidget {
  const _HowToPlayCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xFFE3E8F2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 700;

            final steps = const [
              _HowStep(
                number: '1',
                icon: Icons.touch_app_outlined,
                title: 'Audit',
                description: 'Klik bagian mockup yang menurutmu bermasalah.',
              ),
              _HowStep(
                number: '2',
                icon: Icons.low_priority_rounded,
                title: 'Prioritaskan',
                description: 'Urutkan masalah dari yang paling penting.',
              ),
              _HowStep(
                number: '3',
                icon: Icons.workspace_premium_outlined,
                title: 'Evaluasi',
                description: 'Dapatkan skor, bintang, feedback, dan XP.',
              ),
            ];

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.school_outlined, color: _UiUxColors.blue),
                    SizedBox(width: 8),
                    Text(
                      'Cara Bermain',
                      style: TextStyle(
                        color: _UiUxColors.navy,
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                if (compact)
                  for (final step in steps) ...[
                    step,
                    if (step != steps.last) const SizedBox(height: 10),
                  ]
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var index = 0; index < steps.length; index++) ...[
                        Expanded(child: steps[index]),
                        if (index != steps.length - 1)
                          const Padding(
                            padding: EdgeInsets.only(
                              left: 8,
                              right: 8,
                              top: 30,
                            ),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              color: Color(0xFFB4BCCB),
                            ),
                          ),
                      ],
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HowStep extends StatelessWidget {
  const _HowStep({
    required this.number,
    required this.icon,
    required this.title,
    required this.description,
  });

  final String number;
  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _UiUxColors.softBlue,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: _UiUxColors.navy,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                number,
                style: const TextStyle(
                  color: _UiUxColors.gold,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 16, color: _UiUxColors.blue),
                    const SizedBox(width: 5),
                    Text(
                      title,
                      style: const TextStyle(
                        color: _UiUxColors.navy,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    color: Color(0xFF667085),
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MissionSectionHeader extends StatelessWidget {
  const _MissionSectionHeader({required this.completed, required this.total});

  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pilih Mission',
                style: TextStyle(
                  color: _UiUxColors.navy,
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: 3),
              Text(
                'Mulai dari tantangan yang ingin kamu pelajari.',
                style: TextStyle(color: Color(0xFF6C778C), fontSize: 12),
              ),
            ],
          ),
        ),
        if (total > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: _UiUxColors.goldSoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$completed/$total selesai',
              style: const TextStyle(
                color: _UiUxColors.navy,
                fontWeight: FontWeight.w800,
                fontSize: 11,
              ),
            ),
          ),
      ],
    );
  }
}

class _ChapterMissionList extends StatelessWidget {
  const _ChapterMissionList({required this.data, required this.onOpen});

  final _StudioData data;

  final ValueChanged<UiUxMission> onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final chapter in UiUxProgression.chapters) ...[
          _ChapterCard(chapter: chapter, data: data, onOpen: onOpen),
          const SizedBox(height: 18),
        ],
      ],
    );
  }
}

class _ChapterCard extends StatelessWidget {
  const _ChapterCard({
    required this.chapter,
    required this.data,
    required this.onOpen,
  });

  final UiUxChapter chapter;

  final _StudioData data;

  final ValueChanged<UiUxMission> onOpen;

  @override
  Widget build(BuildContext context) {
    final unlocked = UiUxProgression.isChapterUnlocked(
      chapter: chapter,
      missions: data.missions,
      progress: data.progress,
    );

    final completed = UiUxProgression.completedInChapter(
      chapter: chapter,
      missions: data.missions,
      progress: data.progress,
    );

    final published = UiUxProgression.publishedInChapter(
      chapter: chapter,
      missions: data.missions,
    );

    final progress = UiUxProgression.chapterProgress(
      chapter: chapter,
      missions: data.missions,
      progress: data.progress,
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: unlocked ? const Color(0xFFDCE3EF) : const Color(0xFFE6E8EC),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D152C62),
            blurRadius: 16,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ChapterHeader(
            chapter: chapter,
            unlocked: unlocked,
            completed: completed,
            published: published,
            progress: progress,
          ),

          if (unlocked)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  for (
                    var level = chapter.startLevel;
                    level <= chapter.endLevel;
                    level++
                  ) ...[
                    _LevelRow(
                      level: level,
                      chapter: chapter,
                      data: data,
                      onOpen: onOpen,
                    ),

                    if (level != chapter.endLevel) const SizedBox(height: 9),
                  ],
                ],
              ),
            )
          else
            _LockedChapterBody(chapter: chapter),
        ],
      ),
    );
  }
}

class _ChapterHeader extends StatelessWidget {
  const _ChapterHeader({
    required this.chapter,
    required this.unlocked,
    required this.completed,
    required this.published,
    required this.progress,
  });

  final UiUxChapter chapter;

  final bool unlocked;

  final int completed;
  final int published;

  final double progress;

  @override
  Widget build(BuildContext context) {
    final chapterIcon = switch (chapter.number) {
      1 => Icons.search_rounded,
      2 => Icons.dashboard_customize_outlined,
      3 => Icons.accessibility_new_rounded,
      _ => Icons.account_tree_rounded,
    };

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: unlocked
            ? const LinearGradient(colors: [_UiUxColors.navy, _UiUxColors.blue])
            : const LinearGradient(
                colors: [Color(0xFF7C8594), Color(0xFFA4ABB6)],
              ),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(23),
          topRight: Radius.circular(23),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: unlocked ? _UiUxColors.gold : Colors.white24,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              unlocked ? chapterIcon : Icons.lock_rounded,
              color: unlocked ? _UiUxColors.navy : Colors.white,
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CHAPTER ${chapter.number}',
                  style: TextStyle(
                    color: unlocked ? _UiUxColors.gold : Colors.white70,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.3,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  chapter.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                Text(
                  chapter.subtitle,
                  style: const TextStyle(
                    color: Color(0xFFDDE5F5),
                    fontSize: 10,
                  ),
                ),

                if (unlocked && published > 0) ...[
                  const SizedBox(height: 9),

                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: Colors.white24,
                      color: _UiUxColors.gold,
                    ),
                  ),

                  const SizedBox(height: 5),

                  Text(
                    '$completed/$published mission selesai',
                    style: const TextStyle(color: Colors.white70, fontSize: 9),
                  ),
                ],
              ],
            ),
          ),

          if (unlocked)
            Text(
              '${chapter.startLevel}-${chapter.endLevel}',
              style: const TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.w800,
                fontSize: 11,
              ),
            ),
        ],
      ),
    );
  }
}

class _LockedChapterBody extends StatelessWidget {
  const _LockedChapterBody({required this.chapter});

  final UiUxChapter chapter;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Icon(
            Icons.lock_outline_rounded,
            size: 37,
            color: Color(0xFF99A2B1),
          ),

          const SizedBox(height: 10),

          Text(
            'Chapter ${chapter.number} masih terkunci',
            style: const TextStyle(
              color: _UiUxColors.navy,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            'Selesaikan Level ${chapter.startLevel - 1} '
            'untuk membuka ${chapter.title}.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF7A8495),
              fontSize: 11,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelRow extends StatelessWidget {
  const _LevelRow({
    required this.level,
    required this.chapter,
    required this.data,
    required this.onOpen,
  });

  final int level;

  final UiUxChapter chapter;

  final _StudioData data;

  final ValueChanged<UiUxMission> onOpen;

  @override
  Widget build(BuildContext context) {
    final mission = UiUxProgression.missionForLevel(
      level: level,
      missions: data.missions,
    );

    final unlocked = UiUxProgression.isLevelUnlocked(
      level: level,
      missions: data.missions,
      progress: data.progress,
    );

    final completed =
        mission != null &&
        UiUxProgression.isMissionCompleted(
          mission: mission,
          progress: data.progress,
        );

    final progress = mission == null ? null : data.progressFor(mission.id);

    final isBoss = level == chapter.bossLevel;

    if (mission == null) {
      return _UnavailableLevelTile(level: level, isBoss: isBoss);
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: unlocked ? () => onOpen(mission) : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: completed
                ? const Color(0xFFEAF7F0)
                : unlocked
                ? const Color(0xFFF8FAFD)
                : const Color(0xFFF1F3F6),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: completed
                  ? const Color(0xFFB7DFCA)
                  : isBoss && unlocked
                  ? _UiUxColors.gold
                  : const Color(0xFFE0E5ED),
            ),
          ),
          child: Row(
            children: [
              _LevelNumber(
                level: level,
                unlocked: unlocked,
                completed: completed,
                boss: isBoss,
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isBoss)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 3),
                        child: Text(
                          'CHAPTER BOSS',
                          style: TextStyle(
                            color: _UiUxColors.goldDark,
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ),

                    Text(
                      mission.title,
                      style: TextStyle(
                        color: unlocked
                            ? _UiUxColors.navy
                            : const Color(0xFF8D95A2),
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),

                    const SizedBox(height: 3),

                    Text(
                      unlocked
                          ? mission.description
                          : 'Selesaikan level sebelumnya untuk membuka.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF778195),
                        fontSize: 10,
                      ),
                    ),

                    if (unlocked) ...[
                      const SizedBox(height: 7),

                      Wrap(
                        spacing: 7,
                        runSpacing: 5,
                        children: [
                          _MiniLevelTag(
                            icon: Icons.bolt_rounded,
                            text: '${mission.xpReward} XP',
                          ),
                          _MiniLevelTag(
                            icon: Icons.search_rounded,
                            text: '${mission.issues.length} masalah',
                          ),
                          _MiniLevelTag(
                            icon: Icons.speed_rounded,
                            text: mission.difficulty,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(width: 8),

              if (!unlocked)
                const Icon(Icons.lock_rounded, color: Color(0xFFA5ACB8))
              else if (completed)
                Column(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF28785A),
                    ),
                    if (progress != null)
                      Text(
                        '${progress.score}',
                        style: const TextStyle(
                          color: Color(0xFF28785A),
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                  ],
                )
              else
                const Icon(
                  Icons.play_circle_fill_rounded,
                  color: _UiUxColors.blue,
                  size: 30,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LevelNumber extends StatelessWidget {
  const _LevelNumber({
    required this.level,
    required this.unlocked,
    required this.completed,
    required this.boss,
  });

  final int level;

  final bool unlocked;
  final bool completed;
  final bool boss;

  @override
  Widget build(BuildContext context) {
    Color background;

    Color foreground;

    if (completed) {
      background = const Color(0xFF28785A);

      foreground = Colors.white;
    } else if (boss && unlocked) {
      background = _UiUxColors.gold;

      foreground = _UiUxColors.navy;
    } else if (unlocked) {
      background = _UiUxColors.navy;

      foreground = _UiUxColors.gold;
    } else {
      background = const Color(0xFFD8DCE3);

      foreground = const Color(0xFF8B94A2);
    }

    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Center(
        child: completed
            ? const Icon(Icons.check_rounded, color: Colors.white)
            : boss
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.workspace_premium_rounded,
                    size: 14,
                    color: foreground,
                  ),
                  Text(
                    '$level',
                    style: TextStyle(
                      color: foreground,
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              )
            : Text(
                '$level',
                style: TextStyle(
                  color: foreground,
                  fontWeight: FontWeight.w900,
                ),
              ),
      ),
    );
  }
}

class _MiniLevelTag extends StatelessWidget {
  const _MiniLevelTag({required this.icon, required this.text});

  final IconData icon;

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: _UiUxColors.blue),
        const SizedBox(width: 3),
        Text(
          text,
          style: const TextStyle(
            color: Color(0xFF6C7789),
            fontSize: 9,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _UnavailableLevelTile extends StatelessWidget {
  const _UnavailableLevelTile({required this.level, required this.isBoss});

  final int level;

  final bool isBoss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F5F7),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE3E6EA)),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
              color: Color(0xFFDCE0E6),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '$level',
                style: const TextStyle(
                  color: Color(0xFF9199A5),
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isBoss)
                  const Text(
                    'CHAPTER BOSS',
                    style: TextStyle(
                      color: Color(0xFF9C895B),
                      fontSize: 8,
                      fontWeight: FontWeight.w900,
                    ),
                  ),

                Text(
                  'Level $level belum dibuat',
                  style: const TextStyle(
                    color: Color(0xFF7C8490),
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 2),

                const Text(
                  'Mission belum dipublikasikan oleh admin.',
                  style: TextStyle(color: Color(0xFFA0A6B0), fontSize: 9),
                ),
              ],
            ),
          ),

          const Icon(Icons.construction_outlined, color: Color(0xFFA1A7B0)),
        ],
      ),
    );
  }
}

// ============================================================
// MISSION SCREEN
// ============================================================

class _UiUxMissionScreen extends StatefulWidget {
  const _UiUxMissionScreen({required this.mission, required this.repository});

  final UiUxMission mission;
  final UiUxGameRepository repository;

  @override
  State<_UiUxMissionScreen> createState() => _UiUxMissionScreenState();
}

class _UiUxMissionScreenState extends State<_UiUxMissionScreen> {
  final _engine = const UiUxGameEngine();

  final Set<String> _foundIssueIds = {};
  final Set<String> _wrongTargets = {};
  final List<String> _priority = [];

  bool _saving = false;

  UiUxEvaluation? _evaluation;

  int get _currentStep {
    if (_evaluation != null) {
      return 3;
    }

    if (_foundIssueIds.length >= widget.mission.issues.length) {
      return 2;
    }

    return 1;
  }

  void _tapTarget(String target) {
    if (_saving || _evaluation != null) {
      return;
    }

    final issue = widget.mission.issueForTarget(target);

    if (issue == null) {
      final firstWrong = !_wrongTargets.contains(target);

      setState(() {
        _wrongTargets.add(target);
      });

      if (firstWrong) {
        _showFeedback(
          icon: Icons.close_rounded,
          title: 'Belum tepat',
          message: 'Area ini bukan masalah utama. Periksa bagian lain.',
          success: false,
        );
      }

      return;
    }

    if (_foundIssueIds.contains(issue.id)) {
      _showFeedback(
        icon: Icons.info_outline_rounded,
        title: 'Sudah ditemukan',
        message: 'Kamu sudah mencatat masalah pada area ini.',
        success: true,
      );

      return;
    }

    setState(() {
      _foundIssueIds.add(issue.id);

      if (!_priority.contains(issue.id)) {
        _priority.add(issue.id);
      }
    });

    _showFeedback(
      icon: Icons.check_circle_rounded,
      title: 'Temuan benar!',
      message: issue.label,
      success: true,
    );
  }

  void _showFeedback({
    required IconData icon,
    required String title,
    required String message,
    required bool success,
  }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: success ? _UiUxColors.navy : const Color(0xFF9B2C2C),
          margin: const EdgeInsets.all(16),
          content: Row(
            children: [
              Icon(icon, color: success ? _UiUxColors.gold : Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(color: Colors.white),
                    children: [
                      TextSpan(
                        text: '$title\n',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      TextSpan(
                        text: message,
                        style: const TextStyle(fontSize: 12),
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

  Future<void> _submit() async {
    if (_foundIssueIds.isEmpty || _saving || _evaluation != null) {
      return;
    }

    final evaluation = _engine.evaluate(
      mission: widget.mission,
      selectedIssueIds: _foundIssueIds.toList(),
      priorityOrder: _priority,
      wrongTargets: _wrongTargets.toList(),
    );

    setState(() {
      _saving = true;
      _evaluation = evaluation;
    });

    var saved = false;
    bool? serverCorrect;
    try {
      final progress = await widget.repository.submitProgress(
        missionId: widget.mission.id,
        completed: evaluation.success,
        score: evaluation.score,
        stars: evaluation.stars,
        xpAwarded: evaluation.xpAwarded,
        result: {
          'schema_version': 2,
          'game_type': 'visual_hotspot',
          'found_issue_ids': _foundIssueIds.toList(),
          'priority_order': List<String>.from(_priority),
          'wrong_targets': _wrongTargets.toList(),
          'correct_selected': evaluation.correctSelected,
          'missed_issues': evaluation.missedIssues,
        },
      );
      if (progress.lastResult['correct'] is bool) {
        serverCorrect = progress.lastResult['correct'] as bool;
      }
      saved = true;
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(userErrorMessage(error, action: 'Penyimpanan progres')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
    if (!mounted) return;
    await showArenaResult(
      context,
      success: saved && (serverCorrect ?? evaluation.success),
      message: saved
          ? 'Hasil sudah diperiksa dan progres tersimpan. Lihat rincian untuk mempelajari hasilmu.'
          : 'Hasil sudah diperiksa, tetapi progres belum tersimpan. Periksa koneksi dan coba lagi.',
      category: 'uiux',
    );
  }

  void _retry() {
    if (_saving) {
      return;
    }

    setState(() {
      _foundIssueIds.clear();
      _wrongTargets.clear();
      _priority.clear();
      _evaluation = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final mission = widget.mission;

    return Scaffold(
      backgroundColor: _UiUxColors.background,
      appBar: AppBar(
        actions: [
          uiUxGuideButton(
            context,
            mission.title,
            'Ketuk bagian desain yang bermasalah, lalu atur prioritas temuan.',
          ),
        ],
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Text(
          mission.title,
          style: const TextStyle(
            color: _UiUxColors.navy,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      body: Builder(
        builder: (context) {
          final desktop = MediaQuery.sizeOf(context).width >= 920;

          return Column(
            children: [
              _MissionProgressHeader(currentStep: _currentStep),

              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(desktop ? 24 : 16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1150),
                      child: Column(
                        children: [
                          _MissionBrief(mission: mission, compact: !desktop),

                          const SizedBox(height: 18),

                          if (_evaluation == null)
                            desktop
                                ? Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        flex: 6,
                                        child: _AuditPanel(
                                          mission: mission,
                                          foundIssueIds: _foundIssueIds,
                                          wrongTargets: _wrongTargets,
                                          onTapTarget: _tapTarget,
                                        ),
                                      ),
                                      const SizedBox(width: 18),
                                      Expanded(
                                        flex: 4,
                                        child: _SideMissionPanel(
                                          mission: mission,
                                          foundIssueIds: _foundIssueIds,
                                          priority: _priority,
                                          onReorder: _reorderPriority,
                                        ),
                                      ),
                                    ],
                                  )
                                : Column(
                                    children: [
                                      _AuditPanel(
                                        mission: mission,
                                        foundIssueIds: _foundIssueIds,
                                        wrongTargets: _wrongTargets,
                                        onTapTarget: _tapTarget,
                                      ),
                                      const SizedBox(height: 16),
                                      _SideMissionPanel(
                                        mission: mission,
                                        foundIssueIds: _foundIssueIds,
                                        priority: _priority,
                                        onReorder: _reorderPriority,
                                      ),
                                    ],
                                  )
                          else
                            _ResultExperience(
                              evaluation: _evaluation!,
                              mission: mission,
                              saving: _saving,
                              onRetry: _retry,
                              onFinish: () => Navigator.of(context).pop(),
                            ),

                          if (_evaluation == null) ...[
                            const SizedBox(height: 20),
                            _SubmitPanel(
                              found: _foundIssueIds.length,
                              total: mission.issues.length,
                              saving: _saving,
                              onSubmit: _submit,
                            ),
                          ],

                          const SizedBox(height: 32),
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
    );
  }

  void _reorderPriority(int oldIndex, int newIndex) {
    if (_saving ||
        _evaluation != null ||
        oldIndex < 0 ||
        oldIndex >= _priority.length ||
        newIndex < 0 ||
        newIndex >= _priority.length) {
      return;
    }

    setState(() {
      final id = _priority.removeAt(oldIndex);

      _priority.insert(newIndex, id);
    });
  }
}

class _MissionProgressHeader extends StatelessWidget {
  const _MissionProgressHeader({required this.currentStep});

  final int currentStep;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Row(
            children: [
              _StepIndicator(
                number: 1,
                title: 'Audit',
                active: currentStep >= 1,
                completed: currentStep > 1,
              ),
              const _StepLine(),
              _StepIndicator(
                number: 2,
                title: 'Prioritas',
                active: currentStep >= 2,
                completed: currentStep > 2,
              ),
              const _StepLine(),
              _StepIndicator(
                number: 3,
                title: 'Hasil',
                active: currentStep >= 3,
                completed: false,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({
    required this.number,
    required this.title,
    required this.active,
    required this.completed,
  });

  final int number;
  final String title;
  final bool active;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: active ? _UiUxColors.navy : const Color(0xFFE5E9F0),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: completed
                ? const Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: _UiUxColors.gold,
                  )
                : Text(
                    '$number',
                    style: TextStyle(
                      color: active
                          ? _UiUxColors.gold
                          : const Color(0xFF8C96A8),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: TextStyle(
            color: active ? _UiUxColors.navy : const Color(0xFF8C96A8),
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _StepLine extends StatelessWidget {
  const _StepLine();

  @override
  Widget build(BuildContext context) {
    return const Expanded(
      child: Padding(
        padding: EdgeInsets.only(bottom: 18),
        child: Divider(thickness: 2, color: Color(0xFFDCE2EC)),
      ),
    );
  }
}

class _MissionBrief extends StatelessWidget {
  const _MissionBrief({required this.mission, required this.compact});

  final UiUxMission mission;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: _UiUxColors.gold,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'MISSION ${mission.curriculumOrder}',
                style: const TextStyle(
                  color: _UiUxColors.navy,
                  fontSize: 9,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 7),
            _DifficultyBadge(difficulty: mission.difficulty),
          ],
        ),

        const SizedBox(height: 12),

        Text(
          mission.objective,
          style: TextStyle(
            color: Colors.white,
            fontSize: compact ? 18 : 21,
            height: 1.25,
            fontWeight: FontWeight.w900,
          ),
        ),

        const SizedBox(height: 8),

        Text(
          mission.scenario,
          style: const TextStyle(
            color: Color(0xFFDCE6FF),
            height: 1.55,
            fontSize: 12,
          ),
        ),

        const SizedBox(height: 12),

        Row(
          children: [
            const Icon(Icons.bolt_rounded, color: _UiUxColors.gold, size: 18),
            const SizedBox(width: 5),
            Text(
              '${mission.xpReward} XP',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.fromLTRB(
        compact ? 18 : 24,
        18,
        compact ? 12 : 20,
        10,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_UiUxColors.navy, _UiUxColors.blue],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: compact
          ? Column(
              children: [
                text,
                const SizedBox(height: 4),
                const Align(
                  alignment: Alignment.centerRight,
                  child: _MascotMentor(pose: _MascotPose.inspect, width: 105),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: text),
                const SizedBox(width: 18),
                const _MascotMentor(pose: _MascotPose.inspect, width: 130),
              ],
            ),
    );
  }
}

// ============================================================
// AUDIT PANEL
// ============================================================

class _AuditPanel extends StatelessWidget {
  const _AuditPanel({
    required this.mission,
    required this.foundIssueIds,
    required this.wrongTargets,
    required this.onTapTarget,
  });

  final UiUxMission mission;
  final Set<String> foundIssueIds;
  final Set<String> wrongTargets;
  final ValueChanged<String> onTapTarget;

  @override
  Widget build(BuildContext context) {
    return _GamePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _PanelHeader(
            icon: Icons.touch_app_outlined,
            number: '01',
            title: 'Audit desain',
            subtitle: 'Klik bagian mockup yang menurutmu bermasalah.',
          ),

          const SizedBox(height: 14),

          _FoundProgress(
            found: foundIssueIds.length,
            total: mission.issues.length,
            wrong: wrongTargets.length,
          ),

          const SizedBox(height: 18),

          _PhonePreview(
            preview: mission.preview,
            issues: mission.issues,
            foundIssueIds: foundIssueIds,
            wrongTargets: wrongTargets,
            enabled: true,
            onTapTarget: onTapTarget,
          ),

          if (foundIssueIds.isNotEmpty) ...[
            const SizedBox(height: 20),

            const Text(
              'Temuan berhasil',
              style: TextStyle(
                color: _UiUxColors.navy,
                fontWeight: FontWeight.w900,
              ),
            ),

            const SizedBox(height: 8),

            for (final issue in mission.issues.where(
              (issue) => foundIssueIds.contains(issue.id),
            ))
              _FoundIssueTile(issue: issue),
          ],
        ],
      ),
    );
  }
}

class _FoundProgress extends StatelessWidget {
  const _FoundProgress({
    required this.found,
    required this.total,
    required this.wrong,
  });

  final int found;
  final int total;
  final int wrong;

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? 0.0 : found / total;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _UiUxColors.softBlue,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(
                Icons.search_rounded,
                size: 18,
                color: _UiUxColors.blue,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  '$found dari $total masalah ditemukan',
                  style: const TextStyle(
                    color: _UiUxColors.navy,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (wrong > 0)
                Text(
                  '$wrong salah klik',
                  style: const TextStyle(
                    color: Color(0xFFA13B3B),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),

          const SizedBox(height: 8),

          ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: const Color(0xFFDCE4F4),
              color: _UiUxColors.blue,
            ),
          ),
        ],
      ),
    );
  }
}

class _FoundIssueTile extends StatelessWidget {
  const _FoundIssueTile({required this.issue});

  final UiUxIssue issue;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF7F0),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFC9E8D9)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            color: Color(0xFF28785A),
            size: 19,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  issue.label,
                  style: const TextStyle(
                    color: _UiUxColors.navy,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${issue.category} • Severity ${issue.severity}',
                  style: const TextStyle(color: Color(0xFF617067), fontSize: 9),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// PRIORITY PANEL
// ============================================================

class _SideMissionPanel extends StatelessWidget {
  const _SideMissionPanel({
    required this.mission,
    required this.foundIssueIds,
    required this.priority,
    required this.onReorder,
  });

  final UiUxMission mission;
  final Set<String> foundIssueIds;
  final List<String> priority;
  final void Function(int, int) onReorder;

  @override
  Widget build(BuildContext context) {
    return _GamePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _PanelHeader(
            icon: Icons.low_priority_rounded,
            number: '02',
            title: 'Susun prioritas',
            subtitle: 'Geser masalah paling penting ke posisi teratas.',
          ),

          const SizedBox(height: 14),

          const _MascotTip(
            message: 'Dahulukan masalah yang paling berdampak pada pengguna.',
          ),

          const SizedBox(height: 16),

          if (priority.isEmpty)
            const _EmptyPriority()
          else
            ReorderableListView.builder(
              buildDefaultDragHandles: false,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: priority.length,
              onReorderItem: onReorder,
              itemBuilder: (context, index) {
                final id = priority[index];

                final issue = mission.issues.firstWhere(
                  (item) => item.id == id,
                );

                return _PriorityTile(
                  key: ValueKey(id),
                  index: index,
                  issue: issue,
                );
              },
            ),

          if (foundIssueIds.length < mission.issues.length) ...[
            const SizedBox(height: 12),

            Text(
              'Temukan ${mission.issues.length - foundIssueIds.length} masalah lagi untuk audit lengkap.',
              style: const TextStyle(color: Color(0xFF7A8496), fontSize: 10),
            ),
          ],
        ],
      ),
    );
  }
}

class _PriorityTile extends StatelessWidget {
  const _PriorityTile({
    required super.key,
    required this.index,
    required this.issue,
  });

  final int index;
  final UiUxIssue issue;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFD),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFE0E6F0)),
      ),
      child: ListTile(
        dense: true,
        leading: CircleAvatar(
          radius: 15,
          backgroundColor: _UiUxColors.navy,
          foregroundColor: _UiUxColors.gold,
          child: Text(
            '${index + 1}',
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900),
          ),
        ),
        title: Text(
          issue.label,
          style: const TextStyle(
            color: _UiUxColors.navy,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
        subtitle: Text(
          '${issue.category} • Severity ${issue.severity}',
          style: const TextStyle(fontSize: 9),
        ),
        trailing: ReorderableDragStartListener(
          index: index,
          child: const Icon(
            Icons.drag_indicator_rounded,
            color: Color(0xFF7C879A),
          ),
        ),
      ),
    );
  }
}

class _MascotTip extends StatelessWidget {
  const _MascotTip({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const _MascotMentor(pose: _MascotPose.thinking, width: 66),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: _UiUxColors.goldSoft,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
                bottomRight: Radius.circular(14),
              ),
            ),
            child: Text(
              message,
              style: const TextStyle(
                color: _UiUxColors.navy,
                fontSize: 10,
                height: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyPriority extends StatelessWidget {
  const _EmptyPriority();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFD),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE1E6EE)),
      ),
      child: const Column(
        children: [
          Icon(Icons.touch_app_outlined, size: 34, color: Color(0xFFA1AABC)),
          SizedBox(height: 8),
          Text(
            'Belum ada temuan',
            style: TextStyle(
              color: _UiUxColors.navy,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Klik bagian bermasalah pada mockup terlebih dahulu.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF7A8496), fontSize: 10),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// SUBMIT
// ============================================================

class _SubmitPanel extends StatelessWidget {
  const _SubmitPanel({
    required this.found,
    required this.total,
    required this.saving,
    required this.onSubmit,
  });

  final int found;
  final int total;
  final bool saving;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final ready = found > 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE0E6F0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Siap mengirim review?',
                  style: TextStyle(
                    color: _UiUxColors.navy,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$found/$total masalah ditemukan. '
                  'Pastikan urutan prioritas sudah sesuai.',
                  style: const TextStyle(
                    color: Color(0xFF727E91),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: ready && !saving ? onSubmit : null,
            style: FilledButton.styleFrom(
              backgroundColor: _UiUxColors.navy,
              foregroundColor: _UiUxColors.gold,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            ),
            icon: saving
                ? const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_rounded),
            label: Text(saving ? 'Menyimpan' : 'Kirim Review'),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// RESULT
// ============================================================

class _ResultExperience extends StatelessWidget {
  const _ResultExperience({
    required this.evaluation,
    required this.mission,
    required this.saving,
    required this.onRetry,
    required this.onFinish,
  });

  final UiUxEvaluation evaluation;
  final UiUxMission mission;
  final bool saving;
  final VoidCallback onRetry;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final success = evaluation.success;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE0E6F0)),
      ),
      child: Column(
        children: [
          _MascotMentor(
            pose: success ? _MascotPose.celebrate : _MascotPose.coach,
            width: 145,
          ),

          const SizedBox(height: 6),

          Text(
            success ? 'Mission Selesai!' : 'Coba Review Lagi',
            style: const TextStyle(
              color: _UiUxColors.navy,
              fontSize: 25,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 7),

          Text(
            evaluation.feedback,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF667085), height: 1.5),
          ),

          const SizedBox(height: 20),

          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              _ResultStat(
                icon: Icons.analytics_outlined,
                label: 'Score',
                value: '${evaluation.score}/100',
              ),
              _ResultStat(
                icon: Icons.star_rounded,
                label: 'Bintang',
                value: '${evaluation.stars}/3',
              ),
              _ResultStat(
                icon: Icons.bolt_rounded,
                label: 'XP',
                value: '+${evaluation.xpAwarded}',
              ),
              _ResultStat(
                icon: Icons.search_rounded,
                label: 'Temuan',
                value:
                    '${evaluation.correctSelected.length}/${mission.issues.length}',
              ),
            ],
          ),

          const SizedBox(height: 18),

          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Icon(
                    i < evaluation.stars
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: 35,
                    color: i < evaluation.stars
                        ? _UiUxColors.goldDark
                        : const Color(0xFFD5DAE3),
                  ),
                ),
            ],
          ),

          if (evaluation.missedIssues.isNotEmpty) ...[
            const SizedBox(height: 22),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF6E1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Yang perlu dipelajari lagi',
                    style: TextStyle(
                      color: _UiUxColors.navy,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final id in evaluation.missedIssues)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text(
                        '• ${_issueLabel(mission, id)}',
                        style: const TextStyle(
                          color: Color(0xFF6E5A25),
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 22),

          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: saving ? null : onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba Lagi'),
              ),
              FilledButton.icon(
                onPressed: saving ? null : onFinish,
                style: FilledButton.styleFrom(
                  backgroundColor: _UiUxColors.navy,
                  foregroundColor: _UiUxColors.gold,
                ),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('Selesai'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _issueLabel(UiUxMission mission, String id) {
    for (final issue in mission.issues) {
      if (issue.id == id) {
        return issue.label;
      }
    }

    return id;
  }
}

class _ResultStat extends StatelessWidget {
  const _ResultStat({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 115,
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 10),
      decoration: BoxDecoration(
        color: _UiUxColors.softBlue,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Icon(icon, color: _UiUxColors.blue, size: 20),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              color: _UiUxColors.navy,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: Color(0xFF707B8F), fontSize: 9),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// PHONE MOCKUP
// ============================================================

class _PhonePreview extends StatelessWidget {
  const _PhonePreview({
    required this.preview,
    required this.issues,
    required this.foundIssueIds,
    required this.wrongTargets,
    required this.enabled,
    required this.onTapTarget,
  });

  final UiUxPreview preview;
  final List<UiUxIssue> issues;
  final Set<String> foundIssueIds;
  final Set<String> wrongTargets;
  final bool enabled;
  final ValueChanged<String> onTapTarget;

  UiUxIssue? _issueForTarget(String target) {
    for (final issue in issues) {
      if (issue.target == target) {
        return issue;
      }
    }

    return null;
  }

  bool _found(String target) {
    final issue = _issueForTarget(target);

    return issue != null && foundIssueIds.contains(issue.id);
  }

  Widget _target({required String id, required Widget child}) {
    final found = _found(id);
    final wrong = wrongTargets.contains(id);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? () => onTapTarget(id) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: found
              ? const Color(0xFFEAF7F0)
              : wrong
              ? const Color(0xFFFFEEEE)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: found
                ? const Color(0xFF2F8A65)
                : wrong
                ? const Color(0xFFC54B4B)
                : Colors.transparent,
            width: 2,
          ),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            child,
            if (found)
              const Positioned(
                right: -4,
                top: -4,
                child: CircleAvatar(
                  radius: 9,
                  backgroundColor: Color(0xFF2F8A65),
                  child: Icon(
                    Icons.check_rounded,
                    size: 12,
                    color: Colors.white,
                  ),
                ),
              ),
            if (wrong && !found)
              const Positioned(
                right: -4,
                top: -4,
                child: CircleAvatar(
                  radius: 9,
                  backgroundColor: Color(0xFFC54B4B),
                  child: Icon(
                    Icons.close_rounded,
                    size: 12,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 350),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
        decoration: BoxDecoration(
          color: const Color(0xFFFAFBFD),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: _UiUxColors.navy, width: 5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x18152C62),
              blurRadius: 24,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 50,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFD5D9E1),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),

            const SizedBox(height: 18),

            _target(
              id: 'title',
              child: Text(
                preview.title,
                style: const TextStyle(
                  color: _UiUxColors.navy,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),

            if (preview.subtitle.isNotEmpty) ...[
              const SizedBox(height: 4),
              _target(
                id: 'subtitle',
                child: Text(
                  preview.subtitle,
                  style: const TextStyle(
                    color: Color(0xFF6F7786),
                    fontSize: 11,
                  ),
                ),
              ),
            ],

            const SizedBox(height: 18),

            _target(
              id: 'email_field',
              child: TextField(
                enabled: false,
                decoration: InputDecoration(
                  labelText: preview.emailLabel,
                  prefixIcon: const Icon(Icons.mail_outline_rounded),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),

            _target(
              id: 'password_field',
              child: TextField(
                enabled: false,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: preview.passwordLabel,
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: preview.showPasswordToggle
                      ? const Icon(Icons.visibility_outlined)
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 6),

            Row(
              children: [
                Expanded(
                  child: _target(
                    id: 'remember_me',
                    child: SizedBox(
                      height: 34,
                      child: preview.showRememberMe
                          ? const Row(
                              children: [
                                Icon(Icons.check_box_outline_blank, size: 17),
                                SizedBox(width: 5),
                                Text(
                                  'Ingat saya',
                                  style: TextStyle(fontSize: 10),
                                ),
                              ],
                            )
                          : const SizedBox(),
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: _target(
                    id: 'forgot_password',
                    child: SizedBox(
                      height: 34,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: preview.showForgotPassword
                            ? const Text(
                                'Lupa password?',
                                style: TextStyle(
                                  color: _UiUxColors.blue,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              )
                            : const SizedBox(),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            if (preview.helperText.isNotEmpty) ...[
              const SizedBox(height: 5),
              _target(
                id: 'helper_text',
                child: Text(
                  preview.helperText,
                  style: const TextStyle(color: Color(0xFF777F8C), fontSize: 9),
                ),
              ),
            ],

            const SizedBox(height: 14),

            _target(
              id: 'primary_cta',
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: null,
                  style: FilledButton.styleFrom(
                    disabledBackgroundColor: _UiUxColors.navy,
                    disabledForegroundColor: _UiUxColors.gold,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(
                    preview.primaryCta,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// MASCOT
// ============================================================

enum _MascotPose { welcome, inspect, thinking, celebrate, coach }

class _MascotMentor extends StatelessWidget {
  const _MascotMentor({required this.pose, required this.width});

  final _MascotPose pose;
  final double width;

  @override
  Widget build(BuildContext context) {
    final rotation = switch (pose) {
      _MascotPose.welcome => -0.04,
      _MascotPose.inspect => 0.04,
      _MascotPose.thinking => -0.08,
      _MascotPose.celebrate => 0.06,
      _MascotPose.coach => -0.02,
    };

    final accessory = switch (pose) {
      _MascotPose.welcome => Icons.waving_hand_rounded,
      _MascotPose.inspect => Icons.search_rounded,
      _MascotPose.thinking => Icons.lightbulb_rounded,
      _MascotPose.celebrate => Icons.emoji_events_rounded,
      _MascotPose.coach => Icons.school_rounded,
    };

    return SizedBox(
      width: width,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Transform.rotate(
            angle: rotation,
            child: Image.asset(
              AppBrand.mascotAsset,
              width: width,
              fit: BoxFit.contain,
            ),
          ),

          Positioned(
            right: 2,
            top: 4,
            child: Container(
              width: width * 0.28,
              height: width * 0.28,
              decoration: BoxDecoration(
                color: _UiUxColors.gold,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [
                  BoxShadow(color: Color(0x22000000), blurRadius: 8),
                ],
              ),
              child: Icon(
                accessory,
                size: width * 0.14,
                color: _UiUxColors.navy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// COMMON UI
// ============================================================

class _GamePanel extends StatelessWidget {
  const _GamePanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE0E6F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D152C62),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _PanelHeader extends StatelessWidget {
  const _PanelHeader({
    required this.icon,
    required this.number,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String number;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 39,
          height: 39,
          decoration: BoxDecoration(
            color: _UiUxColors.navy,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: _UiUxColors.gold, size: 21),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$number • $title',
                style: const TextStyle(
                  color: _UiUxColors.navy,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: Color(0xFF758094),
                  fontSize: 10,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DifficultyBadge extends StatelessWidget {
  const _DifficultyBadge({required this.difficulty});

  final String difficulty;

  @override
  Widget build(BuildContext context) {
    final label = switch (difficulty) {
      'advanced' => 'ADVANCED',
      'intermediate' => 'INTERMEDIATE',
      _ => 'BEGINNER',
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: _UiUxColors.goldSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: _UiUxColors.navy,
          fontSize: 8,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _EmptyMissionCard extends StatelessWidget {
  const _EmptyMissionCard();

  @override
  Widget build(BuildContext context) {
    return const _GamePanel(
      child: Column(
        children: [
          _MascotMentor(pose: _MascotPose.coach, width: 110),
          SizedBox(height: 8),
          Text(
            'Mission belum tersedia',
            style: TextStyle(
              color: _UiUxColors.navy,
              fontWeight: FontWeight.w900,
            ),
          ),
          SizedBox(height: 5),
          Text(
            'Mission UI/UX baru akan muncul setelah dipublikasikan oleh admin.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF727E91), fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _StudioLoading extends StatelessWidget {
  const _StudioLoading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(color: _UiUxColors.blue),
    );
  }
}

class _StudioError extends StatelessWidget {
  const _StudioError({required this.error, required this.onRetry});

  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: _GamePanel(
            child: Column(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 44,
                  color: Color(0xFFA43F3F),
                ),
                const SizedBox(height: 12),
                const Text(
                  'UI/UX Studio gagal dimuat',
                  style: TextStyle(
                    color: _UiUxColors.navy,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  error,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF727E91),
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// COLORS
// ============================================================

abstract final class _UiUxColors {
  static const navy = Color(0xFF152C62);

  static const blue = Color(0xFF315BB9);

  static const gold = Color(0xFFFFD66D);

  static const goldDark = Color(0xFFD29A1B);

  static const goldSoft = Color(0xFFFFF4D2);

  static const softBlue = Color(0xFFEDF2FF);

  static const background = Color(0xFFF5F7FC);
}

// ============================================================
// DATA
// ============================================================

class _StudioData {
  const _StudioData({required this.missions, required this.progress});

  final List<UiUxMission> missions;
  final List<UiUxPlayerProgress> progress;

  int get completedCount {
    var count = 0;

    for (final mission in missions) {
      final item = progressFor(mission.id);

      if (item?.completed == true) {
        count++;
      }
    }

    return count;
  }

  UiUxPlayerProgress? progressFor(String missionId) {
    for (final item in progress) {
      if (item.missionId == missionId) {
        return item;
      }
    }

    return null;
  }
}
