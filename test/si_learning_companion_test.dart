import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/courses/domain/models/course_learning_content.dart';
import 'package:si_learning/features/courses/presentation/widgets/si_learning_companion.dart';

void main() {
  testWidgets('timer starts on request, pauses, resumes, and resets', (
    tester,
  ) async {
    var now = DateTime(2026, 10, 21, 10);
    await tester.pumpWidget(_app(now: () => now));

    expect(find.text('10:00'), findsOneWidget);
    now = now.add(const Duration(minutes: 1));
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('10:00'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Mulai fokus'));
    await tester.pump();
    now = now.add(const Duration(seconds: 75));
    await tester.pump(const Duration(seconds: 75));
    expect(find.text('08:45'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Jeda'));
    await tester.pump();
    now = now.add(const Duration(minutes: 5));
    await tester.pump(const Duration(minutes: 5));
    expect(find.text('08:45'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Lanjutkan'));
    await tester.pump();
    now = now.add(const Duration(seconds: 45));
    await tester.pump(const Duration(seconds: 45));
    expect(find.text('08:00'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Atur ulang'));
    await tester.pump();
    expect(find.text('10:00'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Mulai fokus'), findsOneWidget);
    now = now.add(const Duration(minutes: 2));
    await tester.pump(const Duration(minutes: 2));
    expect(find.text('10:00'), findsOneWidget);
  });

  testWidgets('timer catches up after delays, stops at zero, and disposes', (
    tester,
  ) async {
    var now = DateTime(2026, 10, 21, 10);
    await tester.pumpWidget(_app(now: () => now));
    await tester.tap(find.widgetWithText(FilledButton, 'Mulai fokus'));
    await tester.pump();

    // One callback after a long suspension must use elapsed time, not tick count.
    now = now.add(const Duration(minutes: 11));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('00:00'), findsOneWidget);
    expect(
      find.text('Sesi fokus selesai. Ambil jeda singkat sebelum lanjut.'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Mulai sesi baru'));
    await tester.pump();
    expect(find.text('10:00'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    now = now.add(const Duration(minutes: 12));
    await tester.pump(const Duration(minutes: 12));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'reflection reveals relevant guidance and resets on role changes',
    (tester) async {
      await tester.pumpWidget(_app());
      expect(find.textContaining('Petakan mahasiswa'), findsNothing);
      await _tapVisible(tester, find.text('Lihat inspirasi'));
      expect(find.textContaining('Petakan mahasiswa'), findsOneWidget);

      await _tapVisible(
        tester,
        find.widgetWithText(ChoiceChip, 'Perancang data'),
      );
      expect(find.textContaining('Petakan mahasiswa'), findsNothing);
      expect(find.textContaining('Data apa yang perlu'), findsOneWidget);
      expect(find.textContaining('Pisahkan mahasiswa'), findsNothing);
      await _tapVisible(tester, find.text('Lihat inspirasi'));
      expect(find.textContaining('Pisahkan mahasiswa'), findsOneWidget);

      await _tapVisible(tester, find.widgetWithText(ChoiceChip, 'Pengembang'));
      expect(find.textContaining('Pisahkan mahasiswa'), findsNothing);
      expect(find.textContaining('Dua mahasiswa memilih'), findsOneWidget);
      await _tapVisible(tester, find.text('Lihat inspirasi'));
      expect(find.textContaining('satu transaksi di server'), findsOneWidget);
      await _tapVisible(tester, find.text('Tutup inspirasi'));
      expect(find.textContaining('satu transaksi di server'), findsNothing);
    },
  );

  testWidgets(
    'lesson changes hide inspiration and preserve the focus session',
    (tester) async {
      var now = DateTime(2026, 10, 21, 10);
      await tester.pumpWidget(_app(now: () => now));
      await tester.tap(find.widgetWithText(FilledButton, 'Mulai fokus'));
      await tester.pump();
      now = now.add(const Duration(seconds: 30));
      await tester.pump(const Duration(seconds: 30));
      await _tapVisible(tester, find.text('Lihat inspirasi'));
      expect(find.textContaining('Petakan mahasiswa'), findsOneWidget);

      await tester.pumpWidget(
        _app(now: () => now, lessonTitle: 'Pemodelan proses bisnis'),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Petakan mahasiswa'), findsNothing);
      expect(find.textContaining('Pemodelan proses bisnis'), findsOneWidget);
      expect(find.text('09:30'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Jeda'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('supports narrow screens and disabled animations', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(disableAnimations: true));
    await _tapVisible(
      tester,
      find.widgetWithText(ChoiceChip, 'Perancang data'),
    );
    await _tapVisible(tester, find.text('Lihat inspirasi'));

    expect(find.textContaining('Pisahkan mahasiswa'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'configured reflections replace defaults and reset a shrinking role list',
    (tester) async {
      final prompts = List.generate(
        6,
        (index) => LessonReflection(
          role: 'Peran ${index + 1}',
          prompt: 'Kasus operasional ${index + 1}',
          inspiration: 'Inspirasi operasional ${index + 1}',
        ),
      );
      await tester.pumpWidget(_app(reflectionPrompts: prompts));
      expect(find.byType(ChoiceChip), findsNWidgets(6));
      expect(find.text('Coba terapkan pada sistem kampus'), findsNothing);
      await _tapVisible(tester, find.widgetWithText(ChoiceChip, 'Peran 6'));
      await _tapVisible(tester, find.text('Lihat inspirasi'));
      expect(find.text('Inspirasi operasional 6'), findsOneWidget);

      await tester.pumpWidget(
        _app(
          reflectionPrompts: const [
            LessonReflection(
              role: 'Auditor',
              prompt: 'Kasus audit akses',
              inspiration: 'Periksa log akses',
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ChoiceChip), findsOneWidget);
      expect(find.text('Kasus audit akses'), findsOneWidget);
      expect(find.text('Inspirasi operasional 6'), findsNothing);
      expect(find.text('Periksa log akses'), findsNothing);
      await _tapVisible(tester, find.text('Lihat inspirasi'));
      expect(find.text('Periksa log akses'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'configured duration updates idle timers and applies after reset during a session',
    (tester) async {
      var now = DateTime(2026, 10, 22, 10);
      await tester.pumpWidget(_app(now: () => now, focusDurationMinutes: 15));
      expect(find.text('15:00'), findsOneWidget);
      await tester.pumpWidget(_app(now: () => now, focusDurationMinutes: 20));
      expect(find.text('20:00'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Mulai fokus'));
      await tester.pump();
      now = now.add(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));

      await tester.pumpWidget(_app(now: () => now, focusDurationMinutes: 5));
      expect(find.text('19:00'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Jeda'), findsOneWidget);
      expect(find.text('Sesi berikutnya: 5 menit.'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Atur ulang'));
      await tester.pump();
      expect(find.text('05:00'), findsOneWidget);
      expect(find.text('Sesi berikutnya: 5 menit.'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Mulai fokus'), findsOneWidget);
    },
  );

  testWidgets(
    'different lessons with identical titles hide the previous inspiration',
    (tester) async {
      await tester.pumpWidget(_app(lessonId: 'lesson-a'));
      await _tapVisible(tester, find.text('Lihat inspirasi'));
      expect(find.textContaining('Petakan mahasiswa'), findsOneWidget);

      await tester.pumpWidget(_app(lessonId: 'lesson-b'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Petakan mahasiswa'), findsNothing);
      expect(find.text('Lihat inspirasi'), findsOneWidget);
    },
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Widget _app({
  DateTime Function()? now,
  String lessonTitle = 'Analisis kebutuhan',
  String? lessonId,
  List<LessonReflection> reflectionPrompts = const [],
  int focusDurationMinutes = 10,
  bool disableAnimations = false,
}) => MaterialApp(
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(disableAnimations: disableAnimations),
      child: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: SiLearningCompanion(
            courseTitle: 'Analisis dan Perancangan Sistem',
            lessonTitle: lessonTitle,
            lessonId: lessonId,
            reflectionPrompts: reflectionPrompts,
            focusDurationMinutes: focusDurationMinutes,
            now: now,
          ),
        ),
      ),
    ),
  ),
);
