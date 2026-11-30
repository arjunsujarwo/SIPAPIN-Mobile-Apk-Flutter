import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../domain/models/course.dart';
import '../../domain/models/course_learning_content.dart';
import '../providers/course_learning_provider.dart';
import '../widgets/admin_content_validation.dart';
import '../widgets/lesson_text_format.dart';
import 'course_lesson_preview_screen.dart';

class AdminLessonEditorScreen extends StatefulWidget {
  const AdminLessonEditorScreen({
    required this.course,
    this.lesson,
    this.suggestedOrder = 1,
    super.key,
  });
  final Course course;
  final Map<String, dynamic>? lesson;
  final int suggestedOrder;

  @override
  State<AdminLessonEditorScreen> createState() =>
      _AdminLessonEditorScreenState();
}

class _AdminLessonEditorScreenState extends State<AdminLessonEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _content;
  late final TextEditingController _video;
  late final TextEditingController _resource;
  late final TextEditingController _order;
  final _reflections = <_ReflectionFields>[];
  final _retiredReflections = <_ReflectionFields>[];
  late bool _isPublished;
  bool _saving = false;
  String? _saveError;
  String _contentFont = 'default';
  bool _contentFormatted = false;

  @override
  void initState() {
    super.initState();
    final lesson = widget.lesson;
    _title = TextEditingController(text: lesson?['title']?.toString() ?? '');
    _description = TextEditingController(
      text: lesson?['description']?.toString() ?? '',
    );
    final content = LessonTextFormat.decode(
      lesson?['content_text']?.toString() ?? '',
    );
    _content = TextEditingController(text: content.text);
    _contentFont = content.font;
    _contentFormatted = content.formatted;
    _video = TextEditingController(
      text: lesson?['video_url']?.toString() ?? '',
    );
    _resource = TextEditingController(
      text: lesson?['resource_url']?.toString() ?? '',
    );
    _order = TextEditingController(
      text: (lesson?['sort_order'] ?? widget.suggestedOrder).toString(),
    );
    _isPublished = lesson == null ? false : lesson['is_published'] != false;
    if (lesson != null) {
      final model = CourseLesson.fromMap(lesson);
      _reflections.addAll(
        model.reflectionPrompts.map(_ReflectionFields.fromReflection),
      );
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _title,
      _description,
      _content,
      _video,
      _resource,
      _order,
    ]) {
      controller.dispose();
    }
    for (final reflection in [..._reflections, ..._retiredReflections]) {
      reflection.dispose();
    }
    super.dispose();
  }

  List<LessonReflection> _reflectionModels() => _reflections
      .map(
        (fields) => LessonReflection(
          role: fields.role.text.trim(),
          prompt: fields.prompt.text.trim(),
          inspiration: fields.inspiration.text.trim(),
        ),
      )
      .toList();

  String _encodedContent() => LessonTextFormat(
    _content.text.trim(),
    font: _contentFont,
    formatted: _contentFormatted,
  ).encode();

  void _formatSelection(String marker) {
    final selection = _content.selection;
    if (!selection.isValid || selection.isCollapsed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Blok teks yang ingin diformat terlebih dahulu.'),
        ),
      );
      return;
    }
    final text = _content.text;
    final start = selection.start;
    final end = selection.end;
    final selected = text.substring(start, end);
    _content.value = TextEditingValue(
      text: text.replaceRange(start, end, '$marker$selected$marker'),
      selection: TextSelection(
        baseOffset: start + marker.length,
        extentOffset: end + marker.length,
      ),
    );
    setState(() => _contentFormatted = true);
  }

  void _useExamples() {
    setState(() {
      _retiredReflections.addAll(_reflections);
      _reflections
        ..clear()
        ..addAll(
          LessonReflection.defaults.map(_ReflectionFields.fromReflection),
        );
    });
  }

  Future<void> _preview() async {
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<CourseLearningProvider>();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CourseLessonPreviewScreen(
          course: widget.course,
          focusDurationMinutes: provider.focusDurationMinutes,
          lesson: CourseLesson(
            id: widget.lesson?['id']?.toString() ?? 'preview',
            title: _title.text.trim(),
            description: _description.text.trim(),
            contentText: _encodedContent(),
            sortOrder: int.parse(_order.text.trim()),
            isCompleted: false,
            isPublished: _isPublished,
            videoUrl: _video.text.trim(),
            resourceUrl: _resource.text.trim(),
            reflectionPrompts: _reflectionModels(),
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final provider = context.read<CourseLearningProvider>();
    final saved = await provider.saveLesson(
      id: widget.lesson?['id']?.toString(),
      courseId: widget.course.id,
      title: _title.text.trim(),
      description: _description.text.trim(),
      contentText: _encodedContent(),
      videoUrl: _video.text.trim(),
      resourceUrl: _resource.text.trim(),
      sortOrder: int.parse(_order.text.trim()),
      isPublished: _isPublished,
      reflectionPrompts: _reflectionModels(),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saveError = saved
          ? null
          : provider.errorMessage ?? 'Materi belum dapat disimpan. Coba lagi.';
    });
    if (saved) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_saveError!)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        backgroundColor: const Color(0xFFF3F6FC),
        appBar: AppBar(
          title: Text(widget.lesson == null ? 'Tambah materi' : 'Edit materi'),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: AbsorbPointer(
              absorbing: _saving,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.course.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Susun materi yang membantu mahasiswa SI menghubungkan konsep, proses bisnis, dan solusi digital.',
                        style: TextStyle(height: 1.5),
                      ),
                      if (_saveError != null) ...[
                        const SizedBox(height: 16),
                        Semantics(
                          liveRegion: true,
                          child: Container(
                            key: const ValueKey('lesson-save-error'),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(_saveError!),
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),
                      _EditorSection(
                        title: '1. Identitas & urutan belajar',
                        subtitle:
                            'Judul dan ringkasan tampil pada peta belajar dan pembaca materi.',
                        children: [
                          TextFormField(
                            key: const ValueKey('lesson-title'),
                            controller: _title,
                            maxLength: 160,
                            decoration: const InputDecoration(
                              labelText: 'Judul materi *',
                              errorMaxLines: 3,
                              hintText: 'Contoh: Memetakan proses bisnis KRS',
                            ),
                            validator: validateContentTitle,
                          ),
                          TextFormField(
                            key: const ValueKey('lesson-description'),
                            controller: _description,
                            minLines: 2,
                            maxLines: 4,
                            maxLength: 5000,
                            decoration: const InputDecoration(
                              labelText: 'Ringkasan / tujuan belajar',
                              hintText:
                                  'Apa yang akan dipahami mahasiswa setelah mempelajari materi ini?',
                              alignLabelWithHint: true,
                            ),
                          ),
                          TextFormField(
                            key: const ValueKey('lesson-order'),
                            controller: _order,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Urutan materi *',
                              errorMaxLines: 3,
                              helperMaxLines: 3,
                              helperText:
                                  'Angka lebih kecil ditampilkan lebih dulu pada peta belajar.',
                            ),
                            validator: validateContentOrder,
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _EditorSection(
                        title: '2. Materi & sumber belajar',
                        subtitle:
                            'Sediakan setidaknya satu sumber sebelum materi diterbitkan.',
                        children: [
                          Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              IconButton(
                                key: const ValueKey('lesson-bold'),
                                tooltip: 'Tebalkan teks terpilih',
                                onPressed: () => _formatSelection('**'),
                                icon: const Icon(Icons.format_bold),
                              ),
                              IconButton(
                                key: const ValueKey('lesson-italic'),
                                tooltip: 'Miringkan teks terpilih',
                                onPressed: () => _formatSelection('*'),
                                icon: const Icon(Icons.format_italic),
                              ),
                              SizedBox(
                                width: 150,
                                child: DropdownButton<String>(
                                  key: const ValueKey('lesson-font'),
                                  isExpanded: true,
                                  value: _contentFont,
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'default',
                                      child: Text(
                                        'Font standar',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'serif',
                                      child: Text(
                                        'Font serif',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'monospace',
                                      child: Text(
                                        'Font monospace',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                  onChanged: (value) => setState(() {
                                    _contentFont = value ?? 'default';
                                    _contentFormatted = true;
                                  }),
                                ),
                              ),
                            ],
                          ),
                          const Text(
                            'Blok teks untuk menebalkan atau memiringkan. Tanda format akan terlihat saat mengedit; gunakan pratinjau untuk melihat hasilnya.',
                          ),
                          TextFormField(
                            key: const ValueKey('lesson-content'),
                            controller: _content,
                            minLines: 8,
                            maxLines: 16,
                            maxLength: 100000,
                            decoration: const InputDecoration(
                              labelText: 'Isi materi',
                              errorMaxLines: 4,
                              alignLabelWithHint: true,
                              hintText:
                                  'Jelaskan konsep, contoh penerapan, dan langkah belajar. Pisahkan paragraf dengan baris kosong.',
                            ),
                            validator: (_) => _encodedContent().length > 100000
                                ? 'Isi materi terlalu panjang setelah diformat. Kurangi teks lalu coba lagi.'
                                : _isPublished &&
                                      _content.text.trim().isEmpty &&
                                      _video.text.trim().isEmpty &&
                                      _resource.text.trim().isEmpty
                                ? 'Isi materi, video, atau bahan belajar wajib tersedia untuk diterbitkan.'
                                : null,
                          ),
                          TextFormField(
                            key: const ValueKey('lesson-video'),
                            controller: _video,
                            keyboardType: TextInputType.url,
                            maxLength: 2048,
                            decoration: const InputDecoration(
                              labelText: 'URL video',
                              errorMaxLines: 4,
                              hintText: 'https://...',
                              prefixIcon: Icon(Icons.play_circle_outline),
                            ),
                            validator: validateContentUrl,
                          ),
                          TextFormField(
                            key: const ValueKey('lesson-resource'),
                            controller: _resource,
                            keyboardType: TextInputType.url,
                            maxLength: 2048,
                            decoration: const InputDecoration(
                              labelText: 'URL bahan belajar',
                              errorMaxLines: 4,
                              hintText: 'https://...',
                              prefixIcon: Icon(Icons.folder_open_outlined),
                            ),
                            validator: validateContentUrl,
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _EditorSection(
                        title: '3. Latihan refleksi SI',
                        subtitle:
                            'Atur sudut pandang, pertanyaan kasus, dan inspirasi jawaban. Daftar kosong menggunakan tiga contoh KRS bawaan.',
                        children: [
                          if (_reflections.isEmpty)
                            const Text(
                              'Contoh bawaan: Analis sistem, Perancang data, dan Pengembang.',
                              style: TextStyle(
                                color: Color(0xFF596C91),
                                height: 1.5,
                              ),
                            ),
                          for (
                            var index = 0;
                            index < _reflections.length;
                            index++
                          )
                            _buildReflection(index),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                key: const ValueKey('add-reflection'),
                                onPressed: _reflections.length >= 6
                                    ? null
                                    : () => setState(
                                        () => _reflections.add(
                                          _ReflectionFields(),
                                        ),
                                      ),
                                icon: const Icon(Icons.add),
                                label: Text(
                                  'Tambah refleksi (${_reflections.length}/6)',
                                ),
                              ),
                              if (_reflections.isEmpty)
                                TextButton.icon(
                                  key: const ValueKey(
                                    'use-default-reflections',
                                  ),
                                  onPressed: _useExamples,
                                  icon: const Icon(Icons.auto_awesome_outlined),
                                  label: const Text('Sesuaikan contoh KRS'),
                                ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _EditorSection(
                        title: '4. Kesiapan materi',
                        subtitle:
                            'Draft disimpan untuk admin. Materi terbit muncul kepada siswa yang mengikuti kursus.',
                        children: [
                          SwitchListTile.adaptive(
                            key: const ValueKey('lesson-published'),
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              _isPublished
                                  ? 'Terbitkan materi'
                                  : 'Simpan sebagai draft',
                            ),
                            subtitle: Text(
                              _isPublished
                                  ? 'Sumber belajar wajib tersedia dan tautannya valid.'
                                  : 'Lengkapi dan pratinjau materi sebelum diterbitkan.',
                            ),
                            value: _isPublished,
                            onChanged: (value) =>
                                setState(() => _isPublished = value),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 12,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('preview-lesson'),
                  onPressed: _saving ? null : _preview,
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('Pratinjau siswa'),
                ),
                FilledButton.icon(
                  key: const ValueKey('save-lesson'),
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(
                    _saving
                        ? 'Menyimpan...'
                        : _isPublished
                        ? 'Simpan & terbitkan'
                        : 'Simpan draft',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReflection(int index) {
    final fields = _reflections[index];
    String? validateRole(String? value) {
      final role = value?.trim() ?? '';
      if (role.length < 2 || role.length > 40) {
        return 'Peran harus berisi 2â€“40 karakter.';
      }
      if (_reflections
              .where(
                (item) =>
                    item.role.text.trim().toLowerCase() == role.toLowerCase(),
              )
              .length >
          1) {
        return 'Gunakan nama peran yang berbeda.';
      }
      return null;
    }

    return Container(
      key: ObjectKey(fields),
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F6FC),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Refleksi ${index + 1}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Hapus refleksi ${index + 1}',
                onPressed: () => setState(() {
                  _retiredReflections.add(_reflections.removeAt(index));
                }),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          TextFormField(
            key: ValueKey('reflection-role-$index'),
            controller: fields.role,
            maxLength: 40,
            decoration: const InputDecoration(
              labelText: 'Sudut pandang / peran *',
              errorMaxLines: 3,
              hintText: 'Contoh: Analis sistem',
            ),
            validator: validateRole,
          ),
          const SizedBox(height: 10),
          TextFormField(
            key: ValueKey('reflection-prompt-$index'),
            controller: fields.prompt,
            minLines: 3,
            maxLines: 6,
            maxLength: 2000,
            decoration: const InputDecoration(
              labelText: 'Kasus & pertanyaan refleksi *',
              errorMaxLines: 3,
              alignLabelWithHint: true,
            ),
            validator: (value) => value?.trim().isEmpty != false
                ? 'Pertanyaan refleksi wajib diisi.'
                : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            key: ValueKey('reflection-inspiration-$index'),
            controller: fields.inspiration,
            minLines: 3,
            maxLines: 6,
            maxLength: 4000,
            decoration: const InputDecoration(
              labelText: 'Inspirasi jawaban *',
              errorMaxLines: 3,
              helperMaxLines: 3,
              helperText: 'Ditampilkan saat siswa memilih Lihat inspirasi.',
              alignLabelWithHint: true,
            ),
            validator: (value) => value?.trim().isEmpty != false
                ? 'Inspirasi jawaban wajib diisi.'
                : null,
          ),
        ],
      ),
    );
  }
}

class _ReflectionFields {
  _ReflectionFields({
    String role = '',
    String prompt = '',
    String inspiration = '',
  }) : role = TextEditingController(text: role),
       prompt = TextEditingController(text: prompt),
       inspiration = TextEditingController(text: inspiration);
  factory _ReflectionFields.fromReflection(LessonReflection reflection) =>
      _ReflectionFields(
        role: reflection.role,
        prompt: reflection.prompt,
        inspiration: reflection.inspiration,
      );
  final TextEditingController role;
  final TextEditingController prompt;
  final TextEditingController inspiration;
  void dispose() {
    role.dispose();
    prompt.dispose();
    inspiration.dispose();
  }
}

class _EditorSection extends StatelessWidget {
  const _EditorSection({
    required this.title,
    required this.subtitle,
    required this.children,
  });
  final String title;
  final String subtitle;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: Color(0xFFDFE7F5)),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 7),
          Text(
            subtitle,
            style: const TextStyle(color: Color(0xFF596C91), height: 1.5),
          ),
          const SizedBox(height: 18),
          for (var index = 0; index < children.length; index++) ...[
            children[index],
            if (index + 1 < children.length) const SizedBox(height: 14),
          ],
        ],
      ),
    ),
  );
}
