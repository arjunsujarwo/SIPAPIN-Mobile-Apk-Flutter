import 'package:flutter/material.dart';

import '../../domain/models/course_learning_content.dart';

class LessonPath extends StatelessWidget {
  const LessonPath({
    required this.lessons,
    required this.selectedId,
    required this.onSelect,
    this.compact = false,
    super.key,
  });

  final List<CourseLesson> lessons;
  final String selectedId;
  final ValueChanged<String> onSelect;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFDFE7F5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.route_outlined,
                color: theme.colorScheme.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Peta belajarmu',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'Pilih materi dan belajar sesuai ritmemu.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          if (compact)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var index = 0; index < lessons.length; index++)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        key: ValueKey('lesson-step-${lessons[index].id}'),
                        tooltip: lessons[index].isCompleted
                            ? 'Materi selesai'
                            : 'Belum selesai',
                        selected: lessons[index].id == selectedId,
                        showCheckmark: false,
                        avatar: Icon(
                          lessons[index].isCompleted
                              ? Icons.check_circle_rounded
                              : Icons.article_outlined,
                          size: 17,
                        ),
                        label: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 210),
                          child: Text(
                            '${index + 1}. ${lessons[index].title}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        onSelected: (_) => onSelect(lessons[index].id),
                      ),
                    ),
                ],
              ),
            )
          else
            for (var index = 0; index < lessons.length; index++) ...[
              _PathStep(
                lesson: lessons[index],
                index: index,
                selected: lessons[index].id == selectedId,
                onTap: () => onSelect(lessons[index].id),
              ),
              if (index < lessons.length - 1)
                Padding(
                  padding: const EdgeInsets.only(left: 24),
                  child: Container(
                    height: 14,
                    width: 2,
                    color: const Color(0xFFDFE7F5),
                  ),
                ),
            ],
        ],
      ),
    );
  }
}

class _PathStep extends StatelessWidget {
  const _PathStep({
    required this.lesson,
    required this.index,
    required this.selected,
    required this.onTap,
  });
  final CourseLesson lesson;
  final int index;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFEAF0FF) : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: ListTile(
        key: ValueKey('lesson-step-${lesson.id}'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        selected: selected,
        onTap: onTap,
        leading: CircleAvatar(
          radius: 18,
          backgroundColor: lesson.isCompleted
              ? const Color(0xFF244CC2)
              : selected
              ? const Color(0xFFFFE7A3)
              : const Color(0xFFF1F4FA),
          child: lesson.isCompleted
              ? const Icon(Icons.check_rounded, color: Colors.white, size: 19)
              : Text(
                  '${index + 1}'.padLeft(2, '0'),
                  style: const TextStyle(
                    color: Color(0xFF132958),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
        ),
        title: Text(
          lesson.title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
        subtitle: Text(
          lesson.isCompleted
              ? 'Selesai'
              : selected
              ? 'Sedang dibaca'
              : 'Siap dipelajari',
          style: const TextStyle(fontSize: 11),
        ),
      ),
    );
  }
}
