import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/branding/app_brand.dart';
import '../../domain/models/course.dart';
import '../../domain/models/course_learning_content.dart';
import '../providers/course_learning_provider.dart';
import '../widgets/admin_content_validation.dart';
import 'admin_lesson_editor_screen.dart';
import 'course_lesson_preview_screen.dart';

part 'admin_learning_settings_dialog.dart';

class AdminCourseContentScreen extends StatelessWidget {
  const AdminCourseContentScreen({required this.course, super.key});
  final Course course;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => context.read<CourseLearningProvider>().createScoped(),
    child: _AdminCourseContentView(course: course),
  );
}

class _AdminCourseContentView extends StatefulWidget {
  const _AdminCourseContentView({required this.course});
  final Course course;
  @override
  State<_AdminCourseContentView> createState() =>
      _AdminCourseContentViewState();
}

class _AdminCourseContentViewState extends State<_AdminCourseContentView> {
  final _searchController = TextEditingController();
  String _status = 'all';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<CourseLearningProvider>().loadAdminContent(
          widget.course.id,
        );
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int _nextOrder(List<Map<String, dynamic>> items) {
    final maximum = items.fold<int>(
      0,
      (value, item) => (item['sort_order'] as num? ?? 0).toInt() > value
          ? (item['sort_order'] as num).toInt()
          : value,
    );
    return (maximum + 1).clamp(0, 9999);
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _editLesson([Map<String, dynamic>? lesson]) async {
    final provider = context.read<CourseLearningProvider>();
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: provider,
          child: AdminLessonEditorScreen(
            course: widget.course,
            lesson: lesson,
            suggestedOrder: _nextOrder(provider.adminLessons),
          ),
        ),
      ),
    );
    if (mounted && saved == true) _notify('Materi berhasil disimpan.');
  }

  void _preview(Map<String, dynamic> lesson) {
    final focus = context.read<CourseLearningProvider>().focusDurationMinutes;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CourseLessonPreviewScreen(
          course: widget.course,
          lesson: CourseLesson.fromMap(lesson),
          focusDurationMinutes: focus,
        ),
      ),
    );
  }

  Future<void> _settings() async {
    final provider = context.read<CourseLearningProvider>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => ChangeNotifierProvider.value(
        value: provider,
        child: _LearningSettingsDialog(courseId: widget.course.id),
      ),
    );
    if (mounted && saved == true) {
      _notify('Pengaturan belajar berhasil disimpan.');
    }
  }

  Future<void> _togglePublished(Map<String, dynamic> item) async {
    final provider = context.read<CourseLearningProvider>();
    final publish = item['is_published'] == false;
    final lesson = CourseLesson.fromMap(item);
    if (publish &&
        lesson.contentText.trim().isEmpty &&
        (lesson.videoUrl?.trim().isEmpty ?? true) &&
        (lesson.resourceUrl?.trim().isEmpty ?? true)) {
      _notify('Lengkapi sumber belajar sebelum menerbitkan materi.');
      await _editLesson(item);
      return;
    }
    final saved = await provider.saveLesson(
      id: lesson.id,
      courseId: widget.course.id,
      title: lesson.title,
      description: lesson.description,
      contentText: lesson.contentText,
      videoUrl: lesson.videoUrl ?? '',
      resourceUrl: lesson.resourceUrl ?? '',
      sortOrder: lesson.sortOrder,
      isPublished: publish,
      reflectionPrompts: lesson.reflectionPrompts,
    );
    if (!mounted) return;
    _notify(
      saved
          ? publish
                ? 'Konten berhasil diterbitkan.'
                : 'Konten disimpan sebagai draft.'
          : provider.errorMessage ?? 'Status belum dapat diubah.',
    );
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus materi?'),
        content: SingleChildScrollView(
          child: Text(
            'Hapus "${item['title']}"?\n\nProgres siswa pada materi ini akan dihapus. Kaitan materi pada game akan dilepas; game tetap tersimpan.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final provider = context.read<CourseLearningProvider>();
    final saved = await provider.deleteLesson(
      item['id'].toString(),
      widget.course.id,
    );
    if (mounted) {
      _notify(
        saved
            ? 'Materi berhasil dihapus.'
            : provider.errorMessage ?? 'Konten belum dapat dihapus.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CourseLearningProvider>();
    final theme = Theme.of(context);
    final busy = provider.isLoading || provider.isSaving;
    final locked = busy || !provider.supportsLearningAuthoring;
    final lessons = provider.adminLessons;
    final published = lessons
        .where((lesson) => lesson['is_published'] != false)
        .length;
    final customReflections = lessons
        .where(
          (lesson) =>
              lesson['reflection_prompts'] is List &&
              (lesson['reflection_prompts'] as List).isNotEmpty,
        )
        .length;
    final items = lessons;
    final query = _searchController.text.trim().toLowerCase();
    final filtered = items.where((item) {
      final status = item['is_published'] != false;
      return (_status == 'all' || (_status == 'published') == status) &&
          '${item['title'] ?? ''} ${item['description'] ?? ''}'
              .toLowerCase()
              .contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FC),
      appBar: AppBar(title: const Text('Kelola Ruang Belajar')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: RefreshIndicator(
            onRefresh: () => provider.loadAdminContent(widget.course.id),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: const Color(0xFF132958),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '${AppBrand.name} LEARNING LAB / ADMIN',
                        style: TextStyle(
                          color: Color(0xFFFFD66D),
                          letterSpacing: 1.3,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        widget.course.title,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Rancang perjalanan belajar: susun materi, siapkan refleksi SI, lalu pratinjau sebelum diterbitkan.',
                        style: TextStyle(color: Color(0xFFE4EBFA), height: 1.6),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilledButton.tonalIcon(
                            key: const ValueKey('learning-settings'),
                            onPressed: locked ? null : _settings,
                            icon: const Icon(Icons.tune_rounded),
                            label: const Text('Pengaturan belajar'),
                          ),
                          FilledButton.icon(
                            key: const ValueKey('add-lesson'),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFFFD66D),
                              foregroundColor: const Color(0xFF132958),
                            ),
                            onPressed: locked ? null : () => _editLesson(),
                            icon: const Icon(Icons.add),
                            label: const Text('Tambah materi'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _MetricChip(
                      icon: Icons.public_outlined,
                      label: '$published materi terbit',
                    ),
                    _MetricChip(
                      icon: Icons.edit_note_outlined,
                      label: '${lessons.length - published} draft',
                    ),
                    _MetricChip(
                      icon: Icons.lightbulb_outline,
                      label: '$customReflections materi dengan refleksi khusus',
                    ),
                    _MetricChip(
                      icon: Icons.timer_outlined,
                      label: 'Fokus ${provider.focusDurationMinutes} menit',
                    ),
                  ],
                ),
                if (!busy &&
                    !provider.supportsLearningAuthoring &&
                    provider.errorMessage == null) ...[
                  const SizedBox(height: 16),
                  Container(
                    key: const ValueKey('authoring-upgrade-required'),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF4DD),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Pengelolaan Ruang Belajar belum siap.',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Layanan Ruang Belajar perlu diperbarui agar draft, refleksi, dan pengaturan fokus tersimpan dengan benar. Konten yang ada tetap bisa dipratinjau.',
                          style: TextStyle(height: 1.5),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              provider.loadAdminContent(widget.course.id),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Periksa kembali'),
                        ),
                      ],
                    ),
                  ),
                ],
                if (provider.errorMessage != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    key: const ValueKey('admin-content-error'),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(provider.errorMessage!),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          key: const ValueKey('retry-admin-content'),
                          onPressed: busy
                              ? null
                              : () =>
                                    provider.loadAdminContent(widget.course.id),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Muat ulang konten'),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                Text(
                  'Materi & peta belajar',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Nomor urutan menentukan posisi materi pada peta belajar siswa.',
                  style: const TextStyle(color: Color(0xFF596C91), height: 1.5),
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const ValueKey('filter-lessons'),
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Cari materi atau ringkasan...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Hapus pencarian',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(_searchController.clear),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final status in const [
                      ('all', 'Semua'),
                      ('published', 'Terbit'),
                      ('draft', 'Draft'),
                    ])
                      ChoiceChip(
                        key: ValueKey('content-status-${status.$1}'),
                        label: Text(status.$2),
                        selected: _status == status.$1,
                        onSelected: (_) => setState(() => _status = status.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (busy) const LinearProgressIndicator(minHeight: 3),
                if (!provider.isLoading &&
                    filtered.isEmpty &&
                    provider.errorMessage == null)
                  Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.menu_book_outlined,
                          size: 40,
                          color: const Color(0xFF244CC2),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          items.isEmpty
                              ? 'Belum ada materi. Mulai dengan menambahkan draft pertamamu.'
                              : 'Tidak ada konten yang sesuai pencarian atau status.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(height: 1.5),
                        ),
                      ],
                    ),
                  ),
                for (final item in filtered)
                  _ContentCard(
                    key: ValueKey('admin-lesson-${item['id']}'),
                    item: item,
                    busy: locked,
                    onEdit: () => _editLesson(item),
                    onPreview: () => _preview(item),
                    onPublish: () => _togglePublished(item),
                    onDelete: () => _delete(item),
                  ),
                const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ContentCard extends StatelessWidget {
  const _ContentCard({
    required this.item,
    required this.busy,
    required this.onEdit,
    required this.onPreview,
    required this.onPublish,
    required this.onDelete,
    super.key,
  });
  final Map<String, dynamic> item;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback? onPreview;
  final VoidCallback onPublish;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final published = item['is_published'] != false;
    const kind = 'lesson';
    final reflectionCount = item['reflection_prompts'] is List
        ? (item['reflection_prompts'] as List).length
        : 0;
    final tags = [
      if ((item['content_text']?.toString() ?? '').trim().isNotEmpty) 'Teks',
      if ((item['video_url']?.toString() ?? '').trim().isNotEmpty) 'Video',
      if ((item['resource_url']?.toString() ?? '').trim().isNotEmpty)
        'Bahan belajar',
      reflectionCount == 0
          ? 'Refleksi KRS bawaan'
          : '$reflectionCount refleksi khusus',
    ];
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: const Color(0xFFEAF0FF),
                  child: Text(
                    (item['sort_order'] ?? 0).toString(),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF244CC2),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item['title']?.toString() ?? 'Konten',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(
                  avatar: Icon(
                    published ? Icons.public : Icons.edit_note,
                    size: 15,
                  ),
                  label: Text(published ? 'Terbit' : 'Draft'),
                  visualDensity: VisualDensity.compact,
                ),
                for (final tag in tags)
                  Text(
                    tag,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF596C91),
                    ),
                  ),
              ],
            ),
            if ((item['description']?.toString() ?? '').isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                item['description'].toString(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(height: 1.5),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  key: ValueKey('edit-$kind-${item['id']}'),
                  onPressed: busy ? null : onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit'),
                ),
                if (onPreview != null)
                  TextButton.icon(
                    key: ValueKey('preview-$kind-${item['id']}'),
                    onPressed: onPreview,
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: const Text('Pratinjau'),
                  ),
                TextButton.icon(
                  key: ValueKey('publish-$kind-${item['id']}'),
                  onPressed: busy ? null : onPublish,
                  icon: Icon(
                    published
                        ? Icons.unpublished_outlined
                        : Icons.publish_rounded,
                    size: 18,
                  ),
                  label: Text(published ? 'Jadikan draft' : 'Terbitkan'),
                ),
                TextButton.icon(
                  key: ValueKey('delete-$kind-${item['id']}'),
                  onPressed: busy ? null : onDelete,
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Hapus'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFDFE7F5)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: const Color(0xFF244CC2)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
