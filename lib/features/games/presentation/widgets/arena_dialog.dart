import 'package:flutter/material.dart';

import '../../../../core/widgets/student_learning_ui.dart';
import 'arena_branding.dart';

const _navy = Color(0xFF142B5C);
const _paleBlue = Color(0xFFF0F4FF);

Widget uiUxGuideButton(
  BuildContext context,
  String title,
  String instruction,
) => IconButton(
  tooltip: 'Cara bermain',
  onPressed: () => showArenaInstructions(
    context,
    category: 'uiux',
    title: title,
    steps: [
      'Baca skenario dan tujuan misi dengan teliti.',
      instruction,
      'Periksa hasil dan baca penjelasan untuk memahami penilaian.',
    ],
  ),
  icon: const Icon(Icons.help_outline_rounded),
);

Future<bool> showArenaInstructions(
  BuildContext context, {
  required String category,
  required String title,
  required List<String> steps,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _ArenaDialogFrame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                ArenaMascot(categoryId: category, size: 88),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PETUNJUK PERMAINAN',
                        style: TextStyle(
                          color: StudentPalette.blue,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .8,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Cara bermain',
                        style: _dialogHeading(dialogContext),
                      ),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF526078),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (var i = 0; i < steps.length; i++) ...[
                      _InstructionStep(number: i + 1, text: steps[i]),
                      if (i < steps.length - 1) const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('arena-guide-start'),
                style: _goldButtonStyle,
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Mulai bermain'),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Nanti'),
            ),
          ],
        ),
      ),
    ) ??
    false;

Future<void> showArenaResult(
  BuildContext context, {
  required bool success,
  required String message,
  String? code,
  String? language,
  String codeTitle = 'Kode program',
  String category = 'arena',
}) async {
  var showDetails = false;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => _ArenaDialogFrame(
        child: showDetails
            ? _ArenaResultDetails(
                success: success,
                message: message,
                code: code,
                language: language,
                codeTitle: codeTitle,
                onBack: () => setDialogState(() => showDetails = false),
              )
            : _ArenaCelebration(
                success: success,
                category: category,
                onContinue: () => Navigator.pop(dialogContext),
                onViewResults: () => setDialogState(() => showDetails = true),
              ),
      ),
    ),
  );
}

class _ArenaDialogFrame extends StatelessWidget {
  const _ArenaDialogFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.sizeOf(context);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: media.height * .9,
        ),
        child: Container(
          padding: EdgeInsets.all(media.width < 380 ? 18 : 24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26),
            boxShadow: const [
              BoxShadow(
                color: Color(0x300A1E42),
                blurRadius: 36,
                offset: Offset(0, 16),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _InstructionStep extends StatelessWidget {
  const _InstructionStep({required this.number, required this.text});
  final int number;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    decoration: BoxDecoration(
      color: _paleBlue,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 15,
          backgroundColor: StudentPalette.gold,
          child: Text(
            '$number',
            style: const TextStyle(color: _navy, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: _navy, height: 1.4, fontSize: 13),
          ),
        ),
      ],
    ),
  );
}

class _ArenaCelebration extends StatelessWidget {
  const _ArenaCelebration({
    required this.success,
    required this.category,
    required this.onContinue,
    required this.onViewResults,
  });
  final bool success;
  final String category;
  final VoidCallback onContinue;
  final VoidCallback onViewResults;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Align(
          alignment: Alignment.topRight,
          heightFactor: .55,
          child: IconButton(
            tooltip: 'Tutup',
            onPressed: onContinue,
            icon: const Icon(Icons.close_rounded, color: _navy),
          ),
        ),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: .55, end: 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 650),
          curve: Curves.elasticOut,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: SizedBox(
            height: 142,
            child: Stack(
              alignment: Alignment.center,
              children: [
                ArenaMascot(categoryId: category, size: 132),
                if (success)
                  Positioned(
                    right: 28,
                    bottom: 6,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        color: StudentPalette.gold,
                        shape: BoxShape.circle,
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(
                          Icons.workspace_premium_rounded,
                          color: _navy,
                          size: 25,
                        ),
                      ),
                    ),
                  ),
                const Positioned(
                  left: 28,
                  top: 22,
                  child: Icon(Icons.auto_awesome, color: StudentPalette.gold),
                ),
                const Positioned(
                  right: 36,
                  top: 18,
                  child: Icon(Icons.star_rounded, color: StudentPalette.gold),
                ),
                const Positioned(
                  left: 54,
                  bottom: 8,
                  child: Icon(
                    Icons.circle,
                    color: StudentPalette.blue,
                    size: 9,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          success ? 'Misi selesai!' : 'Tetap semangat!',
          textAlign: TextAlign.center,
          style: _dialogHeading(context).copyWith(fontSize: 27),
        ),
        const SizedBox(height: 6),
        Text(
          success
              ? 'Kerja bagus! Progresmu berhasil disimpan.'
              : 'Kamu masih bisa memperbaiki jawaban dan mencoba lagi.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFF536078), height: 1.45),
        ),
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: success ? const Color(0xFFEAF5EE) : _paleBlue,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            children: [
              Icon(
                success ? Icons.check_circle_rounded : Icons.lightbulb_rounded,
                color: success ? const Color(0xFF43A66A) : StudentPalette.blue,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  success
                      ? 'Progres tersimpan'
                      : 'Lihat hasil dan saran perbaikan',
                  style: const TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const ValueKey('arena-result-close'),
            style: _goldButtonStyle,
            onPressed: onContinue,
            child: const Text('Lanjut'),
          ),
        ),
        const SizedBox(height: 7),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            key: const ValueKey('arena-result-details'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _navy,
              side: const BorderSide(color: _navy, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: onViewResults,
            child: const Text('Lihat hasil'),
          ),
        ),
      ],
    ),
  );
}

class _ArenaResultDetails extends StatelessWidget {
  const _ArenaResultDetails({
    required this.success,
    required this.message,
    required this.code,
    required this.language,
    required this.codeTitle,
    required this.onBack,
  });
  final bool success;
  final String message;
  final String? code;
  final String? language;
  final String codeTitle;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'Laporan permainan',
              style: _dialogHeading(context).copyWith(fontSize: 21),
            ),
          ),
          IconButton(
            tooltip: 'Kembali ke hasil',
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
        ],
      ),
      Flexible(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                message,
                style: const TextStyle(color: Color(0xFF526078), height: 1.5),
              ),
              if (code != null) ...[
                const SizedBox(height: 16),
                Text(
                  '$codeTitle${language == null ? '' : ' ($language)'}',
                  style: const TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  constraints: const BoxConstraints(maxHeight: 260),
                  width: double.infinity,
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: _navy,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SelectableText(
                      code!,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        color: Colors.white,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),
              ],
              if (!success) ...[
                const SizedBox(height: 12),
                const Text(
                  'Tutup laporan untuk kembali ke permainan dan coba lagi.',
                  style: TextStyle(color: _navy, height: 1.4),
                ),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),
      FilledButton(
        key: const ValueKey('arena-result-close'),
        style: _goldButtonStyle,
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Lanjut'),
      ),
    ],
  );
}

TextStyle _dialogHeading(BuildContext context) => Theme.of(context)
    .textTheme
    .titleLarge!
    .copyWith(color: _navy, fontWeight: FontWeight.w800, height: 1.15);

final _goldButtonStyle = FilledButton.styleFrom(
  backgroundColor: StudentPalette.gold,
  foregroundColor: _navy,
  minimumSize: const Size.fromHeight(48),
  textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
);
