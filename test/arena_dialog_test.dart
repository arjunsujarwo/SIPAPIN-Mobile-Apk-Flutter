import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/presentation/widgets/arena_dialog.dart';

void main() {
  testWidgets(
    'instructions are readable and can be cancelled on a small phone',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      bool? started;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => started = await showArenaInstructions(
                  context,
                  category: 'programming',
                  title: 'Programming Lab',
                  steps: const [
                    'Baca tujuan.',
                    'Susun perintah.',
                    'Jalankan program.',
                  ],
                ),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();
      expect(find.text('Cara bermain'), findsOneWidget);
      expect(find.text('Programming Lab'), findsOneWidget);
      expect(find.text('Susun perintah.'), findsOneWidget);
      await tester.tap(find.text('Nanti'));
      await tester.pumpAndSettle();
      expect(started, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('result preserves generated code and shows save failure', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showArenaResult(
                context,
                success: false,
                message: 'Progres belum tersimpan. Coba lagi.',
                code: 'maju()\nbelok_kanan()',
                language: 'PYTHON',
              ),
              child: const Text('Buka'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    expect(find.text('Tetap semangat!'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('arena-result-details')));
    await tester.pumpAndSettle();
    expect(find.textContaining('belum tersimpan'), findsOneWidget);
    expect(find.text('Kode program (PYTHON)'), findsOneWidget);
    expect(find.textContaining('belok_kanan'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('arena-result-close')));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
