import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../domain/models/course_learning_content.dart';
import '../providers/course_learning_provider.dart';

class BlockChallengeScreen extends StatefulWidget {
  const BlockChallengeScreen({
    required this.courseId,
    required this.challenge,
    super.key,
  });

  final String courseId;
  final BlockChallenge challenge;

  @override
  State<BlockChallengeScreen> createState() => _BlockChallengeScreenState();
}

class _BlockChallengeScreenState extends State<BlockChallengeScreen> {
  static const _defaultBlockIds = [
    'move_forward',
    'turn_left',
    'turn_right',
    'say_hello',
  ];

  final List<String> _selectedBlocks = [];
  final ScrollController _scrollController = ScrollController();
  late BlockChallenge _challenge;
  late int _playerX;
  late int _playerY;
  late int _playerDirection;
  bool _isRunning = false;
  bool _hitWall = false;
  String? _runMessage;

  List<String> get _availableBlockIds => _challenge.availableBlocks.isEmpty
      ? _defaultBlockIds
      : _challenge.availableBlocks;

  bool get _usesDefaultBlockPalette => _challenge.availableBlocks.isEmpty;

  @override
  void initState() {
    super.initState();
    _challenge = widget.challenge;
    _resetPlayer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<CourseLearningProvider>().clearChallengeResult();
      }
    });
  }

  void _resetPlayer() {
    final board = _challenge.gameBoard;
    _playerX = board.startX;
    _playerY = board.startY;
    _playerDirection = board.startDirection;
    _hitWall = false;
    _runMessage = null;
  }

  void _addBlock(String block) {
    if (_isRunning) return;
    if (_selectedBlocks.length >= 30) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Program maksimal berisi 30 blok.')),
      );
      return;
    }
    setState(() => _selectedBlocks.add(block));
  }

  Future<void> _submitAnswer(CourseLearningProvider provider) async {
    if (_isRunning || _selectedBlocks.isEmpty) return;
    final program = List<String>.from(_selectedBlocks);
    setState(() {
      _isRunning = true;
      _resetPlayer();
      _runMessage = 'Robot mulai menjalankan programmu...';
    });

    for (final block in program) {
      await Future<void>.delayed(const Duration(milliseconds: 360));
      if (!mounted) return;
      setState(() {
        if (block == 'turn_left') {
          _playerDirection = (_playerDirection + 3) % 4;
        } else if (block == 'turn_right') {
          _playerDirection = (_playerDirection + 1) % 4;
        } else if (block == 'move_forward') {
          final moves = const [
            (x: 0, y: -1),
            (x: 1, y: 0),
            (x: 0, y: 1),
            (x: -1, y: 0),
          ];
          final next = moves[_playerDirection];
          final board = _challenge.gameBoard;
          final nextX = _playerX + next.x;
          final nextY = _playerY + next.y;
          if (nextX < 0 ||
              nextY < 0 ||
              nextX >= board.size ||
              nextY >= board.size) {
            _hitWall = true;
          } else {
            _playerX = nextX;
            _playerY = nextY;
          }
        }
        _runMessage = _hitWall
            ? 'Robot menabrak batas. Susun ulang blokmu.'
            : 'Menjalankan: ${_blockLabel(block)}';
      });
      if (_hitWall) break;
    }

    if (!mounted) return;
    final accepted = await provider.submitChallenge(
      challengeId: _challenge.id,
      blocks: program,
      courseId: widget.courseId,
    );
    if (!mounted) return;
    final reachedGoal =
        !_hitWall &&
        _playerX == _challenge.gameBoard.goalX &&
        _playerY == _challenge.gameBoard.goalY;
    setState(() {
      _isRunning = false;
      _runMessage = reachedGoal && accepted
          ? 'Sampai tujuan! Programmu berhasil dijalankan.'
          : reachedGoal
          ? 'Papan dan pemeriksaan jawaban tidak cocok. Muat ulang atau hubungi admin.'
          : _hitWall
          ? 'Robot menabrak batas. Coba susun perintah lain.'
          : 'Robot belum sampai ke finish. Ubah urutan atau tambah blok.';
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CourseLearningProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Studio coding'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                'PYTHON',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              controller: _scrollController,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: const Color(0xFF173C3A),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFC8F169),
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: const Text(
                                'MISI LOGIKA',
                                style: TextStyle(
                                  color: Color(0xFF173C3A),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                            const Spacer(),
                            const Icon(
                              Icons.extension_rounded,
                              color: Color(0xFFC8F169),
                            ),
                          ],
                        ),
                        const SizedBox(height: 17),
                        Text(
                          _challenge.title,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          _challenge.description,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.78),
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE7F1E9),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(
                          Icons.widgets_outlined,
                          size: 19,
                          color: Color(0xFF176B5B),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Pilih blok perintah',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        '${_availableBlockIds.length} tersedia',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _usesDefaultBlockPalette
                        ? 'Blok dasar ditampilkan karena tantangan belum memiliki pilihan blok khusus.'
                        : 'Ketuk blok untuk menambahkannya ke program.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 13),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final block in _availableBlockIds)
                        ActionChip(
                          avatar: Icon(
                            _blockIcon(block),
                            size: 18,
                            color: _blockColor(block),
                          ),
                          label: Text(_blockLabel(block)),
                          backgroundColor: _blockColor(
                            block,
                          ).withValues(alpha: 0.1),
                          side: BorderSide(
                            color: _blockColor(block).withValues(alpha: 0.2),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                          onPressed: _isRunning ? null : () => _addBlock(block),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  _GameStage(
                    board: _challenge.gameBoard,
                    playerX: _playerX,
                    playerY: _playerY,
                    playerDirection: _playerDirection,
                    isRunning: _isRunning,
                    onReset: () => setState(_resetPlayer),
                    reachedGoal:
                        !_hitWall &&
                        _playerX == _challenge.gameBoard.goalX &&
                        _playerY == _challenge.gameBoard.goalY,
                    status: _runMessage,
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1DF),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(
                          Icons.account_tree_outlined,
                          size: 19,
                          color: Color(0xFFB66A22),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Program kamu',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _selectedBlocks.isEmpty || _isRunning
                            ? null
                            : () => setState(() {
                                _selectedBlocks.clear();
                                _resetPlayer();
                              }),
                        child: const Text('Bersihkan'),
                      ),
                    ],
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE3E9E2)),
                    ),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(15, 12, 15, 9),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.drag_indicator_rounded,
                                size: 18,
                                color: Color(0xFF87928A),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'SERET UNTUK MENGATUR URUTAN',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: const Color(0xFF87928A),
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${_selectedBlocks.length} blok',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: const Color(0xFF176B5B),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                        SizedBox(
                          height: 180,
                          child: _selectedBlocks.isEmpty
                              ? const _EmptySequence()
                              : ReorderableListView.builder(
                                  primary: false,
                                  physics: const ClampingScrollPhysics(),
                                  buildDefaultDragHandles: false,
                                  padding: const EdgeInsets.all(10),
                                  itemCount: _selectedBlocks.length,
                                  onReorderItem: (oldIndex, newIndex) {
                                    if (_isRunning) return;
                                    setState(() {
                                      final block = _selectedBlocks.removeAt(
                                        oldIndex,
                                      );
                                      _selectedBlocks.insert(newIndex, block);
                                    });
                                  },
                                  itemBuilder: (context, index) {
                                    final block = _selectedBlocks[index];
                                    return _OrderedBlock(
                                      key: ValueKey('$index-$block'),
                                      index: index,
                                      block: block,
                                      onRemove: _isRunning
                                          ? null
                                          : () => setState(
                                              () => _selectedBlocks.removeAt(
                                                index,
                                              ),
                                            ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                  if (provider.errorMessage != null)
                    _ChallengeFeedback(
                      message: provider.errorMessage!,
                      isCorrect: false,
                    )
                  else if (provider.feedbackMessage != null)
                    _ChallengeFeedback(
                      message: provider.feedbackMessage!,
                      isCorrect: provider.lastAnswerCorrect == true,
                    ),
                  if (provider.generatedPython != null) ...[
                    const SizedBox(height: 10),
                    _GeneratedCode(code: provider.generatedPython!),
                  ],
                  const SizedBox(height: 16),
                  if (provider.lastAnswerCorrect == true) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        child: const Text('Kembali ke Arena Game'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            border: const Border(top: BorderSide(color: Color(0xFFE3E9E2))),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 810),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor: const Color(0xFF173C3A),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  onPressed:
                      provider.isSaving || _isRunning || _selectedBlocks.isEmpty
                      ? null
                      : () => _submitAnswer(provider),
                  icon: provider.isSaving || _isRunning
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.play_arrow),
                  label: Text(
                    _isRunning
                        ? 'Robot sedang bergerak...'
                        : _selectedBlocks.isEmpty
                        ? 'Tambahkan blok untuk mulai'
                        : 'Jalankan susunan',
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GameStage extends StatelessWidget {
  const _GameStage({
    required this.board,
    required this.playerX,
    required this.playerY,
    required this.playerDirection,
    required this.isRunning,
    required this.onReset,
    required this.reachedGoal,
    required this.status,
  });

  final BlockGameBoard board;
  final int playerX;
  final int playerY;
  final int playerDirection;
  final bool isRunning;
  final VoidCallback onReset;
  final bool reachedGoal;
  final String? status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = reachedGoal
        ? const Color(0xFF176B5B)
        : theme.colorScheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE3E9E2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFE7F1E9),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.videogame_asset_rounded,
                  color: Color(0xFF176B5B),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Bantu robot mencapai finish',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Ulangi posisi awal',
                onPressed: isRunning ? null : onReset,
                icon: const Icon(Icons.replay_rounded),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            !board.isValid
                ? 'Papan tantangan belum siap. Admin perlu memperbarui urutan solusi dan fungsi game.'
                : status ??
                      'Susun blok, lalu jalankan program untuk melihat robot bergerak.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: board.isValid ? statusColor : const Color(0xFF9C5D25),
              height: 1.4,
              fontWeight: reachedGoal ? FontWeight.w700 : null,
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final cellSize = constraints.maxWidth / board.size;
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: ColoredBox(
                        color: const Color(0xFFF0F4EC),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _GameGridPainter(size: board.size),
                              ),
                            ),
                            Positioned(
                              left: board.goalX * cellSize,
                              top: board.goalY * cellSize,
                              width: cellSize,
                              height: cellSize,
                              child: Center(
                                child: Container(
                                  width: cellSize * 0.72,
                                  height: cellSize * 0.72,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFC8F169),
                                    borderRadius: BorderRadius.circular(
                                      cellSize * 0.22,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.flag_rounded,
                                    color: const Color(0xFF173C3A),
                                    size: cellSize * 0.42,
                                  ),
                                ),
                              ),
                            ),
                            AnimatedPositioned(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                              left: playerX * cellSize,
                              top: playerY * cellSize,
                              width: cellSize,
                              height: cellSize,
                              child: Center(
                                child: AnimatedRotation(
                                  turns: playerDirection / 4,
                                  duration: const Duration(milliseconds: 220),
                                  child: Icon(
                                    Icons.smart_toy_rounded,
                                    color: reachedGoal
                                        ? const Color(0xFF176B5B)
                                        : const Color(0xFF4257A5),
                                    size: cellSize * 0.62,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.smart_toy_outlined,
                size: 17,
                color: Color(0xFF4257A5),
              ),
              const SizedBox(width: 5),
              Text('MULAI', style: theme.textTheme.labelSmall),
              const Spacer(),
              Icon(
                Icons.flag_rounded,
                size: 17,
                color: const Color(0xFF176B5B),
              ),
              const SizedBox(width: 5),
              Text('FINISH', style: theme.textTheme.labelSmall),
            ],
          ),
        ],
      ),
    );
  }
}

class _GameGridPainter extends CustomPainter {
  const _GameGridPainter({required this.size});

  final int size;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final paint = Paint()
      ..color = const Color(0xFFD8E1D7)
      ..strokeWidth = 1;
    final cell = canvasSize.width / size;
    for (var index = 0; index <= size; index++) {
      final offset = index * cell;
      canvas.drawLine(
        Offset(offset, 0),
        Offset(offset, canvasSize.height),
        paint,
      );
      canvas.drawLine(
        Offset(0, offset),
        Offset(canvasSize.width, offset),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_GameGridPainter oldDelegate) => oldDelegate.size != size;
}

class _OrderedBlock extends StatelessWidget {
  const _OrderedBlock({
    required super.key,
    required this.index,
    required this.block,
    required this.onRemove,
  });

  final int index;
  final String block;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final color = _blockColor(block);
    return Card(
      key: key,
      margin: const EdgeInsets.only(bottom: 7),
      color: color.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color.withValues(alpha: 0.18)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: ListTile(
          dense: true,
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ReorderableDragStartListener(
                index: index,
                child: const Icon(Icons.drag_indicator, color: Colors.black45),
              ),
              const SizedBox(width: 3),
              CircleAvatar(
                radius: 13,
                backgroundColor: color,
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          title: Text(
            _blockLabel(block),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          trailing: IconButton(
            tooltip: 'Hapus blok',
            visualDensity: VisualDensity.compact,
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded),
          ),
        ),
      ),
    );
  }
}

class _EmptySequence extends StatelessWidget {
  const _EmptySequence();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        'Ketuk salah satu blok di atas.\nProgrammu akan tersusun di sini.',
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          height: 1.5,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _ChallengeFeedback extends StatelessWidget {
  const _ChallengeFeedback({required this.message, required this.isCorrect});

  final String message;
  final bool isCorrect;

  @override
  Widget build(BuildContext context) {
    final color = isCorrect
        ? const Color(0xFF0F9D78)
        : Theme.of(context).colorScheme.error;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 15),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isCorrect ? Icons.check_circle_rounded : Icons.lightbulb_outline,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: TextStyle(color: color, height: 1.4)),
          ),
        ],
      ),
    );
  }
}

class _GeneratedCode extends StatelessWidget {
  const _GeneratedCode({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF162421),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'HASIL KODE PYTHON',
                  style: TextStyle(
                    color: Color(0xFFC8F169),
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Salin kode',
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: code));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Kode disalin.')),
                  );
                },
                icon: const Icon(Icons.copy_outlined, color: Colors.white70),
              ),
            ],
          ),
          SelectableText(
            code,
            style: const TextStyle(
              color: Colors.white,
              fontFamily: 'monospace',
              height: 1.7,
            ),
          ),
        ],
      ),
    );
  }
}

String _blockLabel(String block) => switch (block) {
  'move_forward' => 'Maju satu langkah',
  'turn_left' => 'Belok kiri',
  'turn_right' => 'Belok kanan',
  'say_hello' => 'Tampilkan "Halo!"',
  _ => 'Blok tidak dikenal',
};

IconData _blockIcon(String block) => switch (block) {
  'move_forward' => Icons.arrow_upward,
  'turn_left' => Icons.turn_left,
  'turn_right' => Icons.turn_right,
  'say_hello' => Icons.chat_bubble_outline,
  _ => Icons.extension_outlined,
};

Color _blockColor(String block) => switch (block) {
  'move_forward' => const Color(0xFF176B5B),
  'turn_left' => const Color(0xFF5B61B8),
  'turn_right' => const Color(0xFFB66A22),
  'say_hello' => const Color(0xFFB34C70),
  _ => const Color(0xFF64736A),
};
