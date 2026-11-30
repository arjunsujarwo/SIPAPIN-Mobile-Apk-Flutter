part of 'programming_mission_admin_screen.dart';

class _MissionEditor extends StatefulWidget {
  const _MissionEditor({this.initial, required this.creating});

  final ArenaMission? initial;
  final bool creating;

  @override
  State<_MissionEditor> createState() => _MissionEditorState();
}

class _MissionEditorState extends State<_MissionEditor> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _levelController;
  late final TextEditingController _sizeController;
  late final TextEditingController _heightController;
  late final TextEditingController _startXController;
  late final TextEditingController _startYController;
  late final TextEditingController _goalXController;
  late final TextEditingController _goalYController;
  late final TextEditingController _xpController;

  late final TextEditingController _maxBlocksController;
  late final TextEditingController _maxInstructionsController;
  late final TextEditingController _maxLoopController;
  late final TextEditingController _maxNestingController;
  late final TextEditingController _stepDelayController;
  late final TextEditingController _curriculumOrderController;

  late int _direction;
  late bool _published;

  late final Set<String> _allowedBlocks;
  late final Set<String> _requiredBlocks;

  late final Set<String> _obstacles;
  late final Set<String> _collectibles;

  bool _editingObstacles = false;
  bool _editingCollectibles = false;
  bool _showAdvancedSettings = false;

  static const _movementBlocks = [
    'forward',
    'backward',
    'left',
    'right',
    'turn_around',
  ];

  static const _logicBlocks = [
    'repeat',
    'repeat_until',
    'if',
    'if_else',
    'while',
  ];

  static const _otherBlocks = ['hello'];

  List<String> get _allBlocks => [
    ..._movementBlocks,
    ..._logicBlocks,
    ..._otherBlocks,
  ];

  @override
  void initState() {
    super.initState();

    _titleController = TextEditingController(text: widget.initial?.title ?? '');

    _descriptionController = TextEditingController(
      text: widget.initial?.description ?? '',
    );

    _levelController = TextEditingController(
      text: '${widget.initial?.level ?? 1}',
    );

    _sizeController = TextEditingController(
      text: '${widget.initial?.size ?? 5}',
    );

    _heightController = TextEditingController(
      text: '${widget.initial?.boardHeight ?? widget.initial?.size ?? 5}',
    );

    _startXController = TextEditingController(
      text: '${widget.initial?.startX ?? 0}',
    );

    _startYController = TextEditingController(
      text: '${widget.initial?.startY ?? 0}',
    );

    _goalXController = TextEditingController(
      text: '${widget.initial?.goalX ?? 2}',
    );

    _goalYController = TextEditingController(
      text: '${widget.initial?.goalY ?? 2}',
    );

    _xpController = TextEditingController(text: '${widget.initial?.xp ?? 20}');

    _maxBlocksController = TextEditingController(
      text: '${widget.initial?.maxBlocks ?? 30}',
    );

    _maxInstructionsController = TextEditingController(
      text: '${widget.initial?.maxInstructions ?? 1000}',
    );

    _maxLoopController = TextEditingController(
      text: '${widget.initial?.maxLoopIterations ?? 100}',
    );

    _maxNestingController = TextEditingController(
      text: '${widget.initial?.maxNestingDepth ?? 6}',
    );

    _stepDelayController = TextEditingController(
      text: '${widget.initial?.stepDelayMs ?? 550}',
    );

    _curriculumOrderController = TextEditingController(
      text: '${widget.initial?.curriculumOrder ?? widget.initial?.level ?? 1}',
    );

    _direction = widget.initial?.direction ?? 0;

    _published = widget.initial?.published ?? false;

    _allowedBlocks = {
      ...(widget.initial?.allowedBlocks ?? const ['forward', 'left', 'right']),
    };

    _requiredBlocks = {...(widget.initial?.requiredBlocks ?? const <String>[])};

    _obstacles = {
      for (final point in widget.initial?.obstacles ?? const <GridPoint>[])
        '${point.x},${point.y}',
    };

    _collectibles = {
      for (final point in widget.initial?.collectibles ?? const <GridPoint>[])
        '${point.x},${point.y}',
    };
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _levelController.dispose();
    _sizeController.dispose();
    _heightController.dispose();
    _startXController.dispose();
    _startYController.dispose();
    _goalXController.dispose();
    _goalYController.dispose();
    _xpController.dispose();

    _maxBlocksController.dispose();
    _maxInstructionsController.dispose();
    _maxLoopController.dispose();
    _maxNestingController.dispose();
    _stepDelayController.dispose();
    _curriculumOrderController.dispose();

    super.dispose();
  }

  int get _boardSize => int.tryParse(_sizeController.text) ?? 5;
  int get _boardHeight => int.tryParse(_heightController.text) ?? 5;

  int get _startX => int.tryParse(_startXController.text) ?? 0;

  int get _startY => int.tryParse(_startYController.text) ?? 0;

  int get _goalX => int.tryParse(_goalXController.text) ?? 2;

  int get _goalY => int.tryParse(_goalYController.text) ?? 2;

  String _pointKey(int x, int y) {
    return '$x,$y';
  }

  bool _isObstacle(int x, int y) {
    return _obstacles.contains(_pointKey(x, y));
  }

  bool _isCollectible(int x, int y) {
    return _collectibles.contains(_pointKey(x, y));
  }

  void _toggleObstacle(int x, int y) {
    if (x == _startX && y == _startY) {
      _showError('Posisi awal karakter tidak dapat dijadikan penghalang.');
      return;
    }

    if (x == _goalX && y == _goalY) {
      _showError('Posisi tujuan tidak dapat dijadikan penghalang.');
      return;
    }

    if (_isCollectible(x, y)) {
      _showError('Penghalang tidak dapat ditempatkan di atas collectible.');
      return;
    }

    final key = _pointKey(x, y);

    setState(() {
      if (_obstacles.contains(key)) {
        _obstacles.remove(key);
      } else {
        _obstacles.add(key);
      }
    });
  }

  void _toggleCollectible(int x, int y) {
    final key = _pointKey(x, y);

    if (_isObstacle(x, y)) {
      _showError('Collectible tidak dapat ditempatkan di atas penghalang.');
      return;
    }

    if (x == _startX && y == _startY) {
      _showError(
        'Collectible tidak dapat ditempatkan pada posisi awal karakter.',
      );
      return;
    }

    if (_collectibles.contains(key)) {
      setState(() {
        _collectibles.remove(key);
      });

      return;
    }

    if (_collectibles.length >= 12) {
      _showError('Maksimal 12 collectible dalam satu mission.');
      return;
    }

    setState(() {
      _collectibles.add(key);
    });
  }

  List<GridPoint> _obstaclePoints() {
    return _parsePoints(_obstacles);
  }

  List<GridPoint> _collectiblePoints() {
    return _parsePoints(_collectibles);
  }

  List<GridPoint> _parsePoints(Set<String> values) {
    final result = <GridPoint>[];

    for (final value in values) {
      final parts = value.split(',');

      if (parts.length != 2) {
        continue;
      }

      final x = int.tryParse(parts[0]);

      final y = int.tryParse(parts[1]);

      if (x == null || y == null) {
        continue;
      }

      result.add(GridPoint(x: x, y: y));
    }

    result.sort((a, b) {
      final byY = a.y.compareTo(b.y);

      if (byY != 0) {
        return byY;
      }

      return a.x.compareTo(b.x);
    });

    return result;
  }

  void _refreshPreview() {
    setState(() {});
  }

  void _save() {
    final level = int.tryParse(_levelController.text);
    final size = int.tryParse(_sizeController.text);
    final height = int.tryParse(_heightController.text);
    final startX = int.tryParse(_startXController.text);
    final startY = int.tryParse(_startYController.text);
    final goalX = int.tryParse(_goalXController.text);
    final goalY = int.tryParse(_goalYController.text);
    final xp = int.tryParse(_xpController.text);
    final maxBlocks = int.tryParse(_maxBlocksController.text);
    final maxInstructions = int.tryParse(_maxInstructionsController.text);
    final maxLoopIterations = int.tryParse(_maxLoopController.text);
    final maxNestingDepth = int.tryParse(_maxNestingController.text);
    final stepDelayMs = int.tryParse(_stepDelayController.text);
    final curriculumOrder = int.tryParse(_curriculumOrderController.text);

    final validForm = _formKey.currentState?.validate() ?? false;
    final invalidAdvanced =
        maxBlocks == null ||
        maxInstructions == null ||
        maxLoopIterations == null ||
        maxNestingDepth == null ||
        stepDelayMs == null ||
        curriculumOrder == null;

    if (invalidAdvanced && !_showAdvancedSettings) {
      setState(() {
        _showAdvancedSettings = true;
      });
      // Collapsed fields must mount before their inline errors can be shown.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _formKey.currentState?.validate();
        }
      });
    }

    if (!validForm ||
        level == null ||
        size == null ||
        height == null ||
        startX == null ||
        startY == null ||
        goalX == null ||
        goalY == null ||
        xp == null ||
        maxBlocks == null ||
        maxInstructions == null ||
        maxLoopIterations == null ||
        maxNestingDepth == null ||
        stepDelayMs == null ||
        curriculumOrder == null) {
      return;
    }

    if (level < 1 || level > 9999) {
      _showError('Nomor level harus antara 1 sampai 9999.');
      return;
    }

    if (xp < 0 || xp > 1000) {
      _showError('XP harus antara 0 sampai 1000.');
      return;
    }

    if (size < 3 || size > 12 || height < 3 || height > 12) {
      _showError('Lebar dan tinggi papan harus antara 3 sampai 12.');
      return;
    }

    if (startX < 0 || startY < 0 || startX >= size || startY >= height) {
      _showError('Posisi awal karakter berada di luar papan.');
      return;
    }

    if (goalX < 0 || goalY < 0 || goalX >= size || goalY >= height) {
      _showError('Posisi tujuan berada di luar papan.');
      return;
    }

    if (startX == goalX && startY == goalY) {
      _showError('Posisi awal dan tujuan tidak boleh sama.');
      return;
    }

    if (_allowedBlocks.isEmpty) {
      _showError('Pilih minimal satu blok.');
      return;
    }

    if (maxBlocks < 1 || maxBlocks > 100) {
      _showError('Maksimal blok harus antara 1 sampai 100.');
      return;
    }

    if (maxInstructions < 1 || maxInstructions > 2000) {
      _showError('Maksimal instruksi harus antara 1 sampai 2000.');
      return;
    }

    if (maxLoopIterations < 1 || maxLoopIterations > 200) {
      _showError('Batas loop harus antara 1 sampai 200.');
      return;
    }

    if (maxNestingDepth < 1 || maxNestingDepth > 8) {
      _showError('Kedalaman logika harus antara 1 sampai 8.');
      return;
    }

    if (stepDelayMs < 80 || stepDelayMs > 1000) {
      _showError('Delay animasi harus antara 80 sampai 1000 ms.');
      return;
    }

    if (curriculumOrder < 1 || curriculumOrder > 9999) {
      _showError('Urutan kurikulum harus antara 1 sampai 9999.');
      return;
    }

    for (final block in _requiredBlocks) {
      if (!_allowedBlocks.contains(block)) {
        _showError(
          'Blok wajib "${_blockLabel(block)}" harus tersedia di palette.',
        );
        return;
      }
    }

    final obstaclePoints = _obstaclePoints();

    final collectiblePoints = _collectiblePoints();

    for (final point in obstaclePoints) {
      if (point.x < 0 || point.y < 0 || point.x >= size || point.y >= height) {
        _showError('Ada penghalang yang berada di luar papan.');
        return;
      }

      if (point.x == startX && point.y == startY) {
        _showError('Penghalang tidak boleh berada pada posisi awal.');
        return;
      }

      if (point.x == goalX && point.y == goalY) {
        _showError('Penghalang tidak boleh berada pada posisi tujuan.');
        return;
      }
    }

    for (final point in collectiblePoints) {
      if (point.x < 0 || point.y < 0 || point.x >= size || point.y >= height) {
        _showError('Ada collectible yang berada di luar papan.');
        return;
      }

      if (point.x == startX && point.y == startY) {
        _showError('Collectible tidak boleh berada pada posisi awal.');
        return;
      }

      if (_obstacles.contains('${point.x},${point.y}')) {
        _showError('Collectible tidak boleh berada di atas penghalang.');
        return;
      }
    }

    final mission = ArenaMission(
      id: widget.initial?.id ?? '',
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      level: level,
      size: size,
      boardHeight: height,
      startX: startX,
      startY: startY,
      direction: _direction,
      goalX: goalX,
      goalY: goalY,
      xp: xp,
      published: _published,
      allowedBlocks: _allowedBlocks.toList(),
      obstacles: obstaclePoints,
      collectibles: collectiblePoints,
      maxBlocks: maxBlocks,
      maxInstructions: maxInstructions,
      maxLoopIterations: maxLoopIterations,
      maxNestingDepth: maxNestingDepth,
      stepDelayMs: stepDelayMs,
      requiredBlocks: _requiredBlocks.toList(),
      curriculumOrder: curriculumOrder,
    );

    final validation = mission.validationError;

    if (validation != null) {
      _showError(validation);
      return;
    }

    Navigator.pop(context, mission);
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final editing = !widget.creating;

    return Dialog(
      insetPadding: const EdgeInsets.all(14),
      backgroundColor: _background,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040, maxHeight: 850),
        child: Column(
          children: [
            _buildDialogHeader(editing),
            const Divider(height: 1, color: _border),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final desktop = constraints.maxWidth >= 760;

                  if (desktop) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 6, child: _buildFormPanel()),
                        const VerticalDivider(width: 1, color: _border),
                        Expanded(
                          flex: 4,
                          child: SingleChildScrollView(
                            child: _buildPreviewPanel(),
                          ),
                        ),
                      ],
                    );
                  }

                  return SingleChildScrollView(
                    child: Column(
                      children: [
                        _buildPreviewPanel(compact: true),
                        const Divider(height: 1, color: _border),
                        _buildFormPanel(scrollable: false),
                      ],
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1, color: _border),
            _buildDialogFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildDialogHeader(bool editing) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 18, 14, 18),
      color: Colors.white,
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: _blue.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(Icons.extension_rounded, color: _blue),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  editing
                      ? 'Edit Programming Mission'
                      : 'Buat Programming Mission',
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  editing
                      ? 'Perbarui mission melalui editor visual.'
                      : 'Buat mission baru untuk dimainkan mahasiswa.',
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Tutup',
            onPressed: () {
              Navigator.pop(context);
            },
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildFormPanel({bool scrollable = true}) {
    final content = Padding(
      padding: const EdgeInsets.all(22),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sectionHeader(
              icon: Icons.edit_note_rounded,
              title: 'Informasi Mission',
              description: 'Informasi utama yang akan dilihat mahasiswa.',
            ),
            const SizedBox(height: 14),
            _textField(
              controller: _titleController,
              label: 'Judul Mission',
              hint: 'Contoh: Ulangi Sampai Tujuan',
              icon: Icons.title_rounded,
            ),
            _textField(
              controller: _descriptionController,
              label: 'Deskripsi',
              hint: 'Jelaskan apa yang harus dilakukan mahasiswa...',
              icon: Icons.description_outlined,
              minLines: 3,
            ),
            Row(
              children: [
                Expanded(
                  child: _textField(
                    controller: _levelController,
                    label: 'Level',
                    hint: '1',
                    icon: Icons.layers_rounded,
                    number: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _textField(
                    controller: _xpController,
                    label: 'Hadiah XP',
                    hint: '50',
                    icon: Icons.stars_rounded,
                    number: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _sectionHeader(
              icon: Icons.grid_view_rounded,
              title: 'Papan Permainan',
              description:
                  'Atur ukuran, posisi awal, tujuan, dan arah karakter.',
            ),
            const SizedBox(height: 14),
            _textField(
              controller: _sizeController,
              label: 'Lebar papan',
              hint: '5',
              icon: Icons.grid_4x4_rounded,
              number: true,
              helper: 'Minimal 3 dan maksimal 12.',
              onChanged: (_) {
                _refreshPreview();
              },
            ),
            _textField(
              controller: _heightController,
              label: 'Tinggi papan',
              hint: '5',
              icon: Icons.height_rounded,
              number: true,
              helper: 'Minimal 3 dan maksimal 12.',
              onChanged: (_) => _refreshPreview(),
            ),
            _coordinateGroup(
              title: 'Posisi awal karakter',
              icon: Icons.smart_toy_rounded,
              xController: _startXController,
              yController: _startYController,
            ),
            const SizedBox(height: 12),
            _coordinateGroup(
              title: 'Posisi tujuan',
              icon: Icons.flag_rounded,
              xController: _goalXController,
              yController: _goalYController,
            ),
            const SizedBox(height: 14),
            const Text(
              'Arah awal karakter',
              style: TextStyle(
                color: _ink,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _directionButton(
                  value: 0,
                  icon: Icons.arrow_upward_rounded,
                  label: 'Atas',
                ),
                _directionButton(
                  value: 1,
                  icon: Icons.arrow_forward_rounded,
                  label: 'Kanan',
                ),
                _directionButton(
                  value: 2,
                  icon: Icons.arrow_downward_rounded,
                  label: 'Bawah',
                ),
                _directionButton(
                  value: 3,
                  icon: Icons.arrow_back_rounded,
                  label: 'Kiri',
                ),
              ],
            ),
            const SizedBox(height: 22),
            _sectionHeader(
              icon: Icons.extension_rounded,
              title: 'Blok yang Tersedia',
              description: 'Pilih perintah yang dapat digunakan mahasiswa.',
            ),
            const SizedBox(height: 14),
            _blockSection(
              title: 'Gerakan',
              icon: Icons.open_with_rounded,
              blocks: _movementBlocks,
            ),
            const SizedBox(height: 12),
            _blockSection(
              title: 'Logika',
              icon: Icons.account_tree_rounded,
              blocks: _logicBlocks,
            ),
            const SizedBox(height: 12),
            _blockSection(
              title: 'Lainnya',
              icon: Icons.chat_bubble_outline_rounded,
              blocks: _otherBlocks,
            ),
            const SizedBox(height: 22),
            _buildAdvancedSettings(),
            const SizedBox(height: 22),
            _sectionHeader(
              icon: Icons.public_rounded,
              title: 'Status Mission',
              description: 'Atur apakah mission sudah dapat dimainkan.',
            ),
            const SizedBox(height: 12),
            Material(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: _border),
              ),
              child: SwitchListTile(
                value: _published,
                activeThumbColor: _blue,
                title: Text(
                  _published ? 'Published' : 'Draft',
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                subtitle: Text(
                  _published
                      ? 'Mission dapat dimainkan mahasiswa.'
                      : 'Mission belum ditampilkan kepada mahasiswa.',
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
                secondary: Icon(
                  _published ? Icons.public_rounded : Icons.edit_note_rounded,
                  color: _published ? _success : _muted,
                ),
                onChanged: (value) {
                  setState(() {
                    _published = value;
                  });
                },
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );

    if (!scrollable) {
      return content;
    }

    return SingleChildScrollView(child: content);
  }

  Widget _buildAdvancedSettings() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              setState(() {
                _showAdvancedSettings = !_showAdvancedSettings;
              });
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: _blue.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.tune_rounded,
                      color: _blue,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pengaturan Lanjutan',
                          style: TextStyle(
                            color: _ink,
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Atur batas program, blok wajib, kecepatan, dan progression.',
                          style: TextStyle(color: _muted, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _showAdvancedSettings
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: _muted,
                  ),
                ],
              ),
            ),
          ),
          if (_showAdvancedSettings) ...[
            const Divider(height: 1, color: _border),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Batas Program',
                    style: TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _textField(
                          controller: _maxBlocksController,
                          label: 'Maksimal Blok',
                          hint: '30',
                          icon: Icons.extension_rounded,
                          number: true,
                          helper: '1–100 blok',
                          onChanged: (_) {
                            _refreshPreview();
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _textField(
                          controller: _maxInstructionsController,
                          label: 'Maks. Instruksi',
                          hint: '1000',
                          icon: Icons.format_list_numbered_rounded,
                          number: true,
                          helper: '1–2000 instruksi',
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _textField(
                          controller: _maxLoopController,
                          label: 'Batas Loop',
                          hint: '100',
                          icon: Icons.loop_rounded,
                          number: true,
                          helper: '1–200 iterasi',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _textField(
                          controller: _maxNestingController,
                          label: 'Kedalaman Logika',
                          hint: '6',
                          icon: Icons.account_tree_rounded,
                          number: true,
                          helper: '1–8 tingkat',
                        ),
                      ),
                    ],
                  ),
                  _textField(
                    controller: _stepDelayController,
                    label: 'Delay Animasi',
                    hint: '550',
                    icon: Icons.speed_rounded,
                    number: true,
                    helper:
                        '80–1000 ms. Nilai lebih besar = gerakan lebih lambat.',
                    onChanged: (_) {
                      _refreshPreview();
                    },
                  ),
                  _textField(
                    controller: _curriculumOrderController,
                    label: 'Urutan Kurikulum',
                    hint: '1',
                    icon: Icons.sort_rounded,
                    number: true,
                    helper: 'Menentukan urutan progression pembelajaran.',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Blok Wajib',
                    style: TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Mahasiswa wajib menggunakan blok yang dipilih agar solusi memenuhi objective mission.',
                    style: TextStyle(color: _muted, fontSize: 10, height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  if (_allowedBlocks.isEmpty)
                    const Text(
                      'Aktifkan blok terlebih dahulu.',
                      style: TextStyle(color: _muted, fontSize: 10),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final block in _allBlocks)
                          if (_allowedBlocks.contains(block))
                            FilterChip(
                              selected: _requiredBlocks.contains(block),
                              label: Text(_blockLabel(block)),
                              onSelected: (selected) {
                                setState(() {
                                  if (selected) {
                                    _requiredBlocks.add(block);
                                  } else {
                                    _requiredBlocks.remove(block);
                                  }
                                });
                              },
                            ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPreviewPanel({bool compact = false}) {
    final size = _boardSize.clamp(3, 12);
    final height = _boardHeight.clamp(3, 12);

    final validStart =
        _startX >= 0 && _startY >= 0 && _startX < size && _startY < height;

    final validGoal =
        _goalX >= 0 && _goalY >= 0 && _goalX < size && _goalY < height;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Row(
            children: [
              Icon(Icons.visibility_rounded, color: _blue, size: 20),
              SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Preview Mission',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Atur penghalang dan collectible langsung melalui board.',
            style: TextStyle(color: _muted, fontSize: 10, height: 1.4),
          ),
          const SizedBox(height: 14),
          _boardEditMode(
            icon: Icons.block_rounded,
            title: 'Edit Penghalang',
            description: 'Klik board untuk menambah atau menghapus penghalang.',
            enabled: _editingObstacles,
            color: _blue,
            onChanged: (value) {
              setState(() {
                _editingObstacles = value;

                if (value) {
                  _editingCollectibles = false;
                }
              });
            },
          ),
          const SizedBox(height: 10),
          _boardEditMode(
            icon: Icons.auto_awesome_rounded,
            title: 'Edit Collectible',
            description: 'Klik board untuk menambah atau menghapus item.',
            enabled: _editingCollectibles,
            color: const Color(0xFFCA8A04),
            onChanged: (value) {
              setState(() {
                _editingCollectibles = value;

                if (value) {
                  _editingObstacles = false;
                }
              });
            },
          ),
          if (_editingObstacles || _editingCollectibles) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8DF),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _gold),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.touch_app_rounded,
                    size: 17,
                    color: Color(0xFFB77A00),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _editingObstacles
                          ? 'Klik kotak kosong untuk menambah penghalang. Klik lagi untuk menghapus.'
                          : 'Klik kotak kosong untuk menambah collectible. Klik lagi untuk menghapus.',
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 9,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _background,
              borderRadius: BorderRadius.circular(18),
            ),
            child: AspectRatio(
              aspectRatio: size / height,
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                itemCount: size * height,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: size,
                  crossAxisSpacing: 3,
                  mainAxisSpacing: 3,
                ),
                itemBuilder: (context, index) {
                  final x = index % size;

                  final y = index ~/ size;

                  final isStart = validStart && x == _startX && y == _startY;

                  final isGoal = validGoal && x == _goalX && y == _goalY;

                  final isObstacle = _isObstacle(x, y);

                  final isCollectible = _isCollectible(x, y);

                  return InkWell(
                    borderRadius: BorderRadius.circular(5),
                    onTap: () {
                      if (_editingObstacles) {
                        _toggleObstacle(x, y);
                        return;
                      }

                      if (_editingCollectibles) {
                        _toggleCollectible(x, y);
                      }
                    },
                    child: _boardCell(
                      isStart: isStart,
                      isGoal: isGoal,
                      isObstacle: isObstacle,
                      isCollectible: isCollectible,
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 16),
          _previewInfo(
            icon: Icons.grid_4x4_rounded,
            label: 'Board',
            value: '$size × $height',
          ),
          _previewInfo(
            icon: Icons.smart_toy_rounded,
            label: 'Start',
            value: '($_startX, $_startY) · ${_directionLabel(_direction)}',
          ),
          _previewInfo(
            icon: Icons.flag_rounded,
            label: 'Goal',
            value: '($_goalX, $_goalY)',
          ),
          _previewInfo(
            icon: Icons.block_rounded,
            label: 'Penghalang',
            value: '${_obstacles.length}',
          ),
          _previewInfo(
            icon: Icons.auto_awesome_rounded,
            label: 'Collectible',
            value: '${_collectibles.length}',
          ),
          _previewInfo(
            icon: Icons.extension_rounded,
            label: 'Blok Aktif',
            value: '${_allowedBlocks.length}',
          ),
          _previewInfo(
            icon: Icons.verified_rounded,
            label: 'Blok Wajib',
            value: '${_requiredBlocks.length}',
          ),
          _previewInfo(
            icon: Icons.rule_rounded,
            label: 'Max Blok',
            value: '${int.tryParse(_maxBlocksController.text) ?? 0}',
          ),
          _previewInfo(
            icon: Icons.speed_rounded,
            label: 'Animasi',
            value: '${int.tryParse(_stepDelayController.text) ?? 0} ms',
          ),
          _previewInfo(
            icon: Icons.stars_rounded,
            label: 'XP',
            value: '${int.tryParse(_xpController.text) ?? 0}',
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8DF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _gold),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.lightbulb_outline_rounded,
                  color: Color(0xFFB77A00),
                  size: 18,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Penghalang dan collectible tidak dapat berada pada kotak yang sama.',
                    style: TextStyle(color: _ink, fontSize: 10, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          if (compact) const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _boardEditMode({
    required IconData icon,
    required String title,
    required String description,
    required bool enabled,
    required Color color,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: enabled ? color.withValues(alpha: 0.08) : _background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: enabled ? color : _border),
      ),
      child: Row(
        children: [
          Icon(icon, color: enabled ? color : _muted),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: const TextStyle(color: _muted, fontSize: 9),
                ),
              ],
            ),
          ),
          Switch(value: enabled, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _boardCell({
    required bool isStart,
    required bool isGoal,
    required bool isObstacle,
    required bool isCollectible,
  }) {
    Widget? child;

    var background = Colors.white;

    var borderColor = _border;

    if (isObstacle) {
      background = const Color(0xFF263238);

      borderColor = const Color(0xFF263238);

      child = const Icon(Icons.block_rounded, color: Colors.white, size: 17);
    }

    if (isCollectible) {
      background = _gold.withValues(alpha: 0.18);

      borderColor = const Color(0xFFE8B62C);

      child = const Icon(
        Icons.auto_awesome_rounded,
        color: Color(0xFFCA8A04),
        size: 18,
      );
    }

    if (isGoal) {
      background = _success.withValues(alpha: 0.10);

      borderColor = _success.withValues(alpha: 0.4);

      child = const Icon(Icons.flag_rounded, color: _success, size: 18);
    }

    if (isStart) {
      background = _blue.withValues(alpha: 0.12);

      borderColor = _blue.withValues(alpha: 0.4);

      child = Icon(_directionIcon(_direction), color: _blue, size: 18);
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: borderColor),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }

  Widget _coordinateGroup({
    required String title,
    required IconData icon,
    required TextEditingController xController,
    required TextEditingController yController,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: _blue, size: 17),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _compactNumberField(label: 'X', controller: xController),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _compactNumberField(label: 'Y', controller: yController),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _compactNumberField({
    required String label,
    required TextEditingController controller,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      onChanged: (_) {
        _refreshPreview();
      },
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Wajib';
        }

        if (int.tryParse(value) == null) {
          return 'Angka';
        }

        return null;
      },
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: _background,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _directionButton({
    required int value,
    required IconData icon,
    required String label,
  }) {
    final selected = _direction == value;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        setState(() {
          _direction = value;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? _blue : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? _blue : _border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: selected ? Colors.white : _blue),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : _ink,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _blockSection({
    required String title,
    required IconData icon,
    required List<String> blocks,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: _blue, size: 17),
              const SizedBox(width: 6),
              Text(
                title,
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final block in blocks)
                FilterChip(
                  selected: _allowedBlocks.contains(block),
                  showCheckmark: true,
                  label: Text(_blockLabel(block)),
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        _allowedBlocks.add(block);
                      } else {
                        _allowedBlocks.remove(block);

                        _requiredBlocks.remove(block);
                      }
                    });
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool number = false,
    int minLines = 1,
    String? helper,
    ValueChanged<String>? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        minLines: minLines,
        maxLines: minLines > 1 ? 5 : 1,
        keyboardType: number
            ? TextInputType.number
            : minLines > 1
            ? TextInputType.multiline
            : TextInputType.text,
        onChanged: onChanged,
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return 'Field ini wajib diisi.';
          }

          if (number && int.tryParse(value) == null) {
            return 'Masukkan angka bulat.';
          }

          return null;
        },
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          helperText: helper,
          prefixIcon: Icon(icon),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Widget _sectionHeader({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: _blue.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: _blue, size: 19),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: const TextStyle(
                  color: _muted,
                  fontSize: 10,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _previewInfo({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: _blue),
          const SizedBox(width: 7),
          Text(label, style: const TextStyle(color: _muted, fontSize: 10)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: _ink,
                fontWeight: FontWeight.w800,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDialogFooter() {
    final status = Text(
      _published
          ? 'Mission akan terlihat oleh mahasiswa.'
          : 'Mission masih berupa draft.',
      style: TextStyle(
        color: _published ? _success : _muted,
        fontSize: 10,
        fontWeight: FontWeight.w600,
      ),
    );
    final cancel = TextButton(
      onPressed: () {
        Navigator.pop(context);
      },
      child: const Text('Batal'),
    );
    final save = FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: _blue,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      ),
      onPressed: _save,
      icon: const Icon(Icons.save_rounded, size: 18),
      label: Text(widget.creating ? 'Buat Mission' : 'Simpan Perubahan'),
    );

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 480) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                status,
                const SizedBox(height: 8),
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: 8,
                  overflowSpacing: 8,
                  overflowAlignment: OverflowBarAlignment.end,
                  children: [cancel, save],
                ),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: status),
              cancel,
              const SizedBox(width: 8),
              save,
            ],
          );
        },
      ),
    );
  }

  String _blockLabel(String block) {
    switch (block) {
      case 'forward':
        return 'Maju';
      case 'backward':
        return 'Mundur';
      case 'left':
        return 'Belok Kiri';
      case 'right':
        return 'Belok Kanan';
      case 'turn_around':
        return 'Putar Balik';
      case 'hello':
        return 'Katakan Halo';
      case 'repeat':
        return 'Ulangi';
      case 'repeat_until':
        return 'Ulangi Sampai';
      case 'if':
        return 'Jika';
      case 'if_else':
        return 'Jika / Selain Itu';
      case 'while':
        return 'Selama';
      default:
        return block;
    }
  }

  String _directionLabel(int value) {
    switch (value) {
      case 0:
        return 'Atas';
      case 1:
        return 'Kanan';
      case 2:
        return 'Bawah';
      case 3:
        return 'Kiri';
      default:
        return '-';
    }
  }

  IconData _directionIcon(int value) {
    switch (value) {
      case 0:
        return Icons.arrow_upward_rounded;
      case 1:
        return Icons.arrow_forward_rounded;
      case 2:
        return Icons.arrow_downward_rounded;
      case 3:
        return Icons.arrow_back_rounded;
      default:
        return Icons.navigation_rounded;
    }
  }
}
