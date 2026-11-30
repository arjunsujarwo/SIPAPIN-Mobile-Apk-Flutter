part of 'admin_course_content_screen.dart';

class _LearningSettingsDialog extends StatefulWidget {
  const _LearningSettingsDialog({required this.courseId});
  final String courseId;
  @override
  State<_LearningSettingsDialog> createState() =>
      _LearningSettingsDialogState();
}

class _LearningSettingsDialogState extends State<_LearningSettingsDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _duration;
  bool _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _duration = TextEditingController(
      text: context
          .read<CourseLearningProvider>()
          .focusDurationMinutes
          .toString(),
    );
  }

  @override
  void dispose() {
    _duration.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final provider = context.read<CourseLearningProvider>();
    final saved = await provider.saveLearningSettings(
      courseId: widget.courseId,
      focusDurationMinutes: int.parse(_duration.text.trim()),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = saved
          ? null
          : provider.errorMessage ?? 'Pengaturan belum dapat disimpan.';
    });
    if (saved) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: const Text('Pengaturan belajar'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Durasi berlaku untuk sesi fokus baru pada kursus ini. Sesi siswa yang sedang berjalan tetap dilanjutkan.',
                style: TextStyle(height: 1.5),
              ),
              const SizedBox(height: 18),
              TextFormField(
                key: const ValueKey('focus-duration'),
                controller: _duration,
                enabled: !_saving,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Durasi fokus (menit)',
                  errorMaxLines: 3,
                  helperText: '5–60 menit',
                ),
                validator: validateFocusDuration,
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const ValueKey('save-settings'),
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Menyimpan...' : 'Simpan pengaturan'),
        ),
      ],
    ),
  );
}
