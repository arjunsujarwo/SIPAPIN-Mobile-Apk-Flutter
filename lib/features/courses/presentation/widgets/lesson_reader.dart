import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/models/course_learning_content.dart';
import 'lesson_text_format.dart';

class LessonReader extends StatelessWidget {
  const LessonReader({
    required this.lesson,
    required this.index,
    required this.total,
    required this.fontSize,
    required this.isSaving,
    required this.justCompleted,
    required this.onDecreaseText,
    required this.onIncreaseText,
    required this.onComplete,
    required this.onPrevious,
    required this.onNext,
    this.preview = false,
    super.key,
  });
  final CourseLesson lesson;
  final int index;
  final int total;
  final double fontSize;
  final bool isSaving;
  final bool justCompleted;
  final VoidCallback? onDecreaseText;
  final VoidCallback? onIncreaseText;
  final VoidCallback onComplete;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = LessonTextFormat.decode(lesson.contentText.trim());
    final text = content.text.trim();
    final wordCount = text.isEmpty ? 0 : text.split(RegExp(r'\s+')).length;
    final readingMinutes = (wordCount / 180).ceil();
    final hasVideo = lesson.videoUrl?.trim().isNotEmpty == true;
    final hasResource = lesson.resourceUrl?.trim().isNotEmpty == true;
    return Container(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 20 : 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFDFE7F5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (preview) ...[
            const _ReadingNotice(
              text:
                  'Pratinjau admin: tampilan materi tanpa pencatatan progres siswa.',
            ),
            const SizedBox(height: 18),
          ],
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _ReaderBadge(
                icon: Icons.auto_stories_outlined,
                label: 'MATERI ${index + 1} / $total',
              ),
              if (wordCount > 0)
                _ReaderBadge(
                  icon: Icons.schedule_rounded,
                  label: 'Â±$readingMinutes menit baca',
                ),
              if (preview)
                _ReaderBadge(
                  icon: lesson.isPublished
                      ? Icons.visibility_outlined
                      : Icons.edit_note_outlined,
                  label: lesson.isPublished ? 'Terbit' : 'Draf',
                ),
              if (!preview && lesson.isCompleted)
                const _ReaderBadge(
                  icon: Icons.check_circle_outline,
                  label: 'Selesai',
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            lesson.title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.25,
              letterSpacing: -0.5,
            ),
          ),
          if (lesson.description.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              lesson.description,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.6,
              ),
            ),
          ],
          const SizedBox(height: 18),
          Wrap(
            spacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Nyamankan bacaanmu',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              IconButton.outlined(
                key: const ValueKey('reader-font-decrease'),
                tooltip: 'Perkecil teks',
                onPressed: onDecreaseText,
                icon: const Icon(Icons.text_decrease_rounded, size: 18),
              ),
              IconButton.outlined(
                key: const ValueKey('reader-font-increase'),
                tooltip: 'Perbesar teks',
                onPressed: onIncreaseText,
                icon: const Icon(Icons.text_increase_rounded, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: Color(0xFFE9EEF8)),
          const SizedBox(height: 24),
          if (text.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: content.formatted
                    ? SelectableText.rich(
                        content.toSpan(
                          theme.textTheme.bodyLarge!.copyWith(
                            fontSize: fontSize,
                            height: 1.85,
                            color: const Color(0xFF253B60),
                          ),
                        ),
                      )
                    : SelectableText(
                        text,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontSize: fontSize,
                          height: 1.85,
                          color: const Color(0xFF253B60),
                        ),
                      ),
              ),
            )
          else
            _ReadingNotice(
              text: hasVideo || hasResource
                  ? 'Materi ini bisa dipelajari melalui video atau bahan pendukung di bawah.'
                  : 'Konten materi sedang disiapkan. Silakan kembali lagi nanti.',
            ),
          if (hasVideo || hasResource) ...[
            const SizedBox(height: 24),
            Text(
              'Bekal eksplorasimu',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            if (hasVideo)
              _ResourceCard(
                icon: Icons.play_circle_outline_rounded,
                title: 'Buka video materi',
                subtitle: 'Lihat konsep dari sudut pandang lain.',
                url: lesson.videoUrl!,
              ),
            if (hasResource)
              _ResourceCard(
                icon: Icons.folder_open_rounded,
                title: 'Buka bahan belajar',
                subtitle: 'Jelajahi referensi dan bahan pendukung.',
                url: lesson.resourceUrl!,
              ),
          ],
          if (!preview) ...[
            const SizedBox(height: 28),
            if (justCompleted)
              Container(
                padding: const EdgeInsets.all(18),
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF5D9),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.celebration_outlined,
                      color: Color(0xFF244CC2),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Progres tersimpan',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF132958),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            onNext == null
                                ? 'Langkah bagus! Kamu bisa meninjau kembali konsep yang sudah dipelajari.'
                                : 'Satu konsep baru dipelajari. Siap melangkah ke materi berikutnya?',
                            style: const TextStyle(
                              color: Color(0xFF435A82),
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (lesson.isCompleted)
              const Align(
                alignment: Alignment.centerLeft,
                child: Chip(
                  avatar: Icon(Icons.verified_outlined, size: 18),
                  label: Text('Materi selesai'),
                ),
              )
            else
              FilledButton.icon(
                key: const ValueKey('complete-lesson'),
                onPressed: isSaving ? null : onComplete,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                ),
                icon: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle_outline_rounded),
                label: Text(
                  isSaving ? 'Menyimpan progres...' : 'Tandai selesai',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            const SizedBox(height: 22),
            const Divider(height: 1, color: Color(0xFFE9EEF8)),
            const SizedBox(height: 18),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('previous-lesson'),
                  onPressed: onPrevious,
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('Materi sebelumnya'),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('next-lesson'),
                  onPressed: onNext,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: const Text('Materi selanjutnya'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ReaderBadge extends StatelessWidget {
  const _ReaderBadge({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
    decoration: BoxDecoration(
      color: const Color(0xFFEAF0FF),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF244CC2)),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xFF435A82),
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ResourceCard extends StatelessWidget {
  const _ResourceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.url,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final String url;

  Future<void> _open(BuildContext context) async {
    final uri = Uri.tryParse(url.trim());
    var opened = false;
    if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
      try {
        opened = await launchUrl(uri);
      } catch (_) {
        opened = false;
      }
    }
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tautan tidak dapat dibuka.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: const Color(0xFFF3F6FC),
      borderRadius: BorderRadius.circular(14),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: Icon(icon, color: const Color(0xFF244CC2)),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.open_in_new_rounded, size: 17),
        onTap: () => _open(context),
      ),
    ),
  );
}

class _ReadingNotice extends StatelessWidget {
  const _ReadingNotice({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xFFF3F6FC),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(
      text,
      style: const TextStyle(color: Color(0xFF596C91), height: 1.6),
    ),
  );
}
