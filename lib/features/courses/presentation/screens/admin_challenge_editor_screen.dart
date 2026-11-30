import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../domain/models/course.dart';
import '../providers/course_learning_provider.dart';
import '../widgets/admin_content_validation.dart';

class AdminChallengeEditorScreen extends StatefulWidget {
  const AdminChallengeEditorScreen({
    required this.course,
    this.challenge,
    this.suggestedOrder = 1,
    super.key,
  });
  final Course course;
  final Map<String, dynamic>? challenge;
  final int suggestedOrder;

  @override
  State<AdminChallengeEditorScreen> createState() =>
      _AdminChallengeEditorScreenState();
}

class _AdminChallengeEditorScreenState
    extends State<AdminChallengeEditorScreen> {
  static const _blocks = {
    'move_forward': 'Maju satu langkah',
    'turn_left': 'Belok kiri',
    'turn_right': 'Belok kanan',
    'say_hello': 'Tampilkan Halo!',
  };
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _solution;
  late final TextEditingController _order;
  late final Set<String> _available;
  late bool _published;
  late String _lessonId;
  bool _saving = false;
  String? _error;

  List<String> _stringList(dynamic value) =>
      value is List ? value.whereType<String>().toList() : [];
  List<String> get _solutionBlocks => _solution.text
      .split(',')
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();

  @override
  void initState() {
    super.initState();
    final challenge = widget.challenge;
    _title = TextEditingController(text: challenge?['title']?.toString() ?? '');
    _description = TextEditingController(
      text: challenge?['description']?.toString() ?? '',
    );
    _solution = TextEditingController(
      text: _stringList(challenge?['solution_blocks']).join(', '),
    );
    _order = TextEditingController(
      text: (challenge?['sort_order'] ?? widget.suggestedOrder).toString(),
    );
    _available = challenge == null
        ? _blocks.keys.toSet()
        : _stringList(challenge['available_blocks']).toSet();
    _published = challenge == null ? false : challenge['is_published'] != false;
    _lessonId = challenge?['lesson_id']?.toString() ?? '';
  }

  @override
  void dispose() {
    for (final controller in [_title, _description, _solution, _order]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _validateSolution(String? _) {
    final solution = _solutionBlocks;
    if (_available.isEmpty ||
        solution.isEmpty ||
        solution.length > 20 ||
        solution.any((block) => !_available.contains(block))) {
      return 'Gunakan 1–20 perintah dari blok yang tersedia.';
    }
    var x = 0;
    var y = 6;
    var direction = 0;
    for (final block in solution) {
      if (block == 'turn_left') {
        direction = (direction + 3) % 4;
      }
      if (block == 'turn_right') {
        direction = (direction + 1) % 4;
      }
      if (block == 'move_forward') {
        const dx = [0, 1, 0, -1];
        const dy = [-1, 0, 1, 0];
        x += dx[direction];
        y += dy[direction];
        if (x < 0 || y < 0 || x >= 7 || y >= 7) {
          return 'Solusi keluar dari papan 7 × 7. Periksa urutan perintah.';
        }
      }
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final provider = context.read<CourseLearningProvider>();
    final saved = await provider.saveChallenge(
      id: widget.challenge?['id']?.toString(),
      courseId: widget.course.id,
      lessonId: _lessonId,
      title: _title.text.trim(),
      description: _description.text.trim(),
      availableBlocks: _available.toList(),
      solutionBlocks: _solutionBlocks,
      sortOrder: int.parse(_order.text.trim()),
      isPublished: _published,
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = saved
          ? null
          : provider.errorMessage ?? 'Tantangan belum dapat disimpan.';
    });
    if (saved) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_error!)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final lessons = context.read<CourseLearningProvider>().adminLessons;
    final linkedId =
        lessons.any((lesson) => lesson['id'].toString() == _lessonId)
        ? _lessonId
        : '';
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.challenge == null ? 'Tambah tantangan' : 'Edit tantangan',
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: AbsorbPointer(
              absorbing: _saving,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.course.title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Tantangan ini dikelola untuk halaman Arena Game siswa.',
                        style: TextStyle(height: 1.5),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(16),
                          color: Theme.of(context).colorScheme.errorContainer,
                          child: Text(_error!),
                        ),
                      ],
                      const SizedBox(height: 22),
                      TextFormField(
                        key: const ValueKey('challenge-title'),
                        controller: _title,
                        maxLength: 160,
                        decoration: const InputDecoration(
                          labelText: 'Judul tantangan *',
                          errorMaxLines: 3,
                        ),
                        validator: validateContentTitle,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        key: const ValueKey('challenge-description'),
                        controller: _description,
                        minLines: 3,
                        maxLines: 6,
                        maxLength: 5000,
                        decoration: const InputDecoration(
                          labelText: 'Instruksi untuk siswa *',
                          alignLabelWithHint: true,
                        ),
                        validator: (value) => value?.trim().isEmpty != false
                            ? 'Instruksi wajib diisi.'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        key: const ValueKey('challenge-lesson'),
                        initialValue: linkedId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Materi terkait (opsional)',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('Tanpa materi terkait'),
                          ),
                          ...lessons.map(
                            (lesson) => DropdownMenuItem(
                              value: lesson['id'].toString(),
                              child: Text(
                                lesson['title']?.toString() ?? 'Materi',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _lessonId = value ?? ''),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        'Blok yang tersedia',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final entry in _blocks.entries)
                            FilterChip(
                              label: Text(entry.value),
                              selected: _available.contains(entry.key),
                              onSelected: (selected) => setState(() {
                                if (selected) {
                                  _available.add(entry.key);
                                } else {
                                  _available.remove(entry.key);
                                }
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      TextFormField(
                        key: const ValueKey('challenge-solution'),
                        controller: _solution,
                        minLines: 2,
                        maxLines: 5,
                        decoration: const InputDecoration(
                          labelText: 'Urutan solusi *',
                          errorMaxLines: 4,
                          helperText:
                              'ID perintah: move_forward, turn_left, turn_right, say_hello. Pisahkan dengan koma. Robot mulai dari kiri bawah menghadap atas; finish mengikuti akhir solusi.',
                          helperMaxLines: 5,
                          alignLabelWithHint: true,
                        ),
                        validator: _validateSolution,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final entry in _blocks.entries)
                            ActionChip(
                              label: Text('+ ${entry.value}'),
                              onPressed: !_available.contains(entry.key)
                                  ? null
                                  : () => setState(() {
                                      _solution.text = [
                                        ..._solutionBlocks,
                                        entry.key,
                                      ].join(', ');
                                    }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      TextFormField(
                        key: const ValueKey('challenge-order'),
                        controller: _order,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Urutan tantangan *',
                          errorMaxLines: 3,
                        ),
                        validator: validateContentOrder,
                      ),
                      const SizedBox(height: 18),
                      SwitchListTile.adaptive(
                        key: const ValueKey('challenge-published'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          _published
                              ? 'Terbitkan ke Arena Game'
                              : 'Simpan sebagai draft',
                        ),
                        value: _published,
                        onChanged: (value) =>
                            setState(() => _published = value),
                      ),
                      const SizedBox(height: 25),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              key: const ValueKey('save-challenge'),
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
                    : _published
                    ? 'Simpan & terbitkan'
                    : 'Simpan draft',
              ),
            ),
          ),
        ),
      ),
    );
  }
}
