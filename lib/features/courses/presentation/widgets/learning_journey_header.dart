import 'package:flutter/material.dart';

import '../../../../core/branding/app_brand.dart';

class LearningJourneyHeader extends StatelessWidget {
  const LearningJourneyHeader({
    required this.title,
    required this.completed,
    required this.total,
    required this.onContinue,
    this.category,
    this.description,
    this.preview = false,
    super.key,
  });

  final String title;
  final String? category;
  final String? description;
  final int completed;
  final int total;
  final VoidCallback? onContinue;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = total == 0 ? 0.0 : completed / total;
    final allDone = total > 0 && completed == total;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width < 600 ? 22 : 32,
          ),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF132958), Color(0xFF244CC2)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(28),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Icon(
                              Icons.hub_outlined,
                              color: Color(0xFFFFD66D),
                              size: 20,
                            ),
                            Text(
                              '${AppBrand.name} LEARNING LAB',
                              style: TextStyle(
                                color: Color(0xFFFFD66D),
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                                letterSpacing: 1.8,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          title,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                            letterSpacing: -0.8,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          description?.trim().isNotEmpty == true
                              ? description!.trim()
                              : 'Pahami konsepnya. Hubungkan dengan dunia nyata. Rancang solusi digitalmu.',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFE4EBFA),
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            if (category?.trim().isNotEmpty == true &&
                                category!.trim().toLowerCase() !=
                                    'sistem informasi')
                              _HeroTag(
                                icon: Icons.category_outlined,
                                text: category!,
                              ),
                            _HeroTag(
                              icon: Icons.auto_stories_outlined,
                              text: preview
                                  ? 'Pratinjau $total materi'
                                  : '$total materi',
                            ),
                            const _HeroTag(
                              icon: Icons.school_outlined,
                              text: 'Sistem Informasi',
                            ),
                          ],
                        ),
                        if (!preview) ...[
                          const SizedBox(height: 24),
                          FilledButton.icon(
                            key: const ValueKey('continue-learning'),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFFFD66D),
                              foregroundColor: const Color(0xFF132958),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 16,
                              ),
                            ),
                            onPressed: onContinue,
                            icon: Icon(
                              allDone
                                  ? Icons.replay_rounded
                                  : Icons.arrow_forward_rounded,
                            ),
                            label: Text(
                              allDone
                                  ? 'Tinjau ulang materi'
                                  : completed == 0
                                  ? 'Mulai perjalanan'
                                  : 'Lanjutkan belajar',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (constraints.maxWidth >= 850) ...[
                    const SizedBox(width: 40),
                    const Expanded(flex: 2, child: _SystemsIllustration()),
                  ],
                ],
              );
            },
          ),
        ),
        if (!preview) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFDFE7F5)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 64,
                  height: 64,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: progress),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 600),
                    builder: (context, value, _) => Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: value,
                            strokeWidth: 6,
                            backgroundColor: const Color(0xFFEAF0FF),
                            color: const Color(0xFF244CC2),
                            semanticsLabel: 'Progres materi',
                          ),
                        ),
                        Text(
                          '${(value * 100).round()}%',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        allDone
                            ? 'Semua materi selesai'
                            : 'Setiap konsep, satu langkah maju.',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '$completed dari $total materi selesai',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (allDone) ...[
                        const SizedBox(height: 4),
                        const Text(
                          'Siap membawa pemahamanmu ke proyek SI berikutnya.',
                          style: TextStyle(color: Color(0xFF244CC2)),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _HeroTag extends StatelessWidget {
  const _HeroTag({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.09),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: const Color(0xFFE4EBFA)),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: const TextStyle(color: Color(0xFFE4EBFA), fontSize: 12),
          ),
        ),
      ],
    ),
  );
}

class _SystemsIllustration extends StatelessWidget {
  const _SystemsIllustration();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.07),
      border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'CARA PIKIR ANAK SI',
          style: TextStyle(
            color: Color(0xFFE4EBFA),
            fontSize: 10,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 22),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _SystemNode(icon: Icons.people_outline, text: 'Manusia'),
            Icon(Icons.add_rounded, color: Colors.white38, size: 16),
            _SystemNode(icon: Icons.account_tree_outlined, text: 'Proses'),
            Icon(Icons.add_rounded, color: Colors.white38, size: 16),
            _SystemNode(icon: Icons.memory_rounded, text: 'Teknologi'),
          ],
        ),
        const SizedBox(height: 24),
        const Divider(color: Colors.white12),
        const SizedBox(height: 14),
        Text(
          'Ide kecil. Dampak nyata.',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: const Color(0xFFFFD66D),
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 7),
        const Text(
          'Hubungkan kebutuhan manusia dengan solusi digital.',
          style: TextStyle(color: Color(0xFFE4EBFA), height: 1.5),
        ),
      ],
    ),
  );
}

class _SystemNode extends StatelessWidget {
  const _SystemNode({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Flexible(
    child: Column(
      children: [
        Icon(icon, size: 27, color: const Color(0xFFFFD66D)),
        const SizedBox(height: 8),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 10),
        ),
      ],
    ),
  );
}
