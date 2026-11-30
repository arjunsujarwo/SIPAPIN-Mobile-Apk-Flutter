import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/courses/domain/models/course.dart';
import 'package:si_learning/features/courses/domain/models/course_learning_content.dart';
import 'package:si_learning/features/courses/presentation/screens/course_lesson_preview_screen.dart';
import 'package:si_learning/features/courses/presentation/widgets/learning_journey_header.dart';
import 'package:si_learning/features/courses/presentation/widgets/lesson_reader.dart';

void main() {
  testWidgets(
    'draft preview uses shared student widgets without providers or progress controls',
    (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.byType(LearningJourneyHeader), findsOneWidget);
      expect(find.byType(LessonReader), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-reader')), findsOneWidget);
      expect(find.text('Draf'), findsOneWidget);
      expect(find.text(_body), findsOneWidget);
      expect(find.textContaining('Pratinjau admin:'), findsOneWidget);
      expect(find.byKey(const ValueKey('complete-lesson')), findsNothing);
      expect(find.byKey(const ValueKey('previous-lesson')), findsNothing);
      expect(find.byKey(const ValueKey('next-lesson')), findsNothing);
      expect(find.byKey(const ValueKey('continue-learning')), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Materi selesai'), findsNothing);
      expect(find.text('Selesai'), findsNothing);
      expect(find.text('Progres tersimpan'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'preview supports real reading controls and configured reflection',
    (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      final original = tester
          .widget<SelectableText>(find.byType(SelectableText))
          .style!
          .fontSize!;
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('reader-font-increase')),
      );
      expect(
        tester
            .widget<SelectableText>(find.byType(SelectableText))
            .style!
            .fontSize,
        original + 1,
      );
      expect(find.text('Buka video materi'), findsOneWidget);
      expect(find.text('Buka bahan belajar'), findsOneWidget);
      expect(find.text('15:00'), findsOneWidget);
      expect(
        find.text('Kasus audit akses sistem perpustakaan.'),
        findsOneWidget,
      );
      expect(find.text('Coba terapkan pada sistem kampus'), findsNothing);

      await _tapVisible(tester, find.text('Lihat inspirasi'));
      expect(
        find.text('Periksa siapa yang dapat mengubah data peminjaman.'),
        findsOneWidget,
      );
      await _tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Mulai fokus'),
      );
      expect(find.widgetWithText(FilledButton, 'Jeda'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(minutes: 20));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('preview fits a narrow screen with larger text', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(textScale: 1.3));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _tapVisible(tester, find.text('Lihat inspirasi'));
    expect(tester.takeException(), isNull);
  });
}

const _course = Course(
  id: 'course-1',
  title: 'Analisis dan Perancangan Sistem',
  slug: 'analisis-perancangan-sistem',
  status: 'draft',
  categoryName: 'Sistem Informasi',
);
const _body =
    'Identifikasi aktor dan hak akses pada sistem informasi organisasi.';
const _lesson = CourseLesson(
  id: 'lesson-1',
  title: 'Menganalisis hak akses pengguna',
  description: 'Bahan pratinjau dari editor admin.',
  contentText: _body,
  sortOrder: 1,
  isCompleted: true,
  isPublished: false,
  videoUrl: 'https://example.com/video',
  resourceUrl: 'https://example.com/resource',
  reflectionPrompts: [
    LessonReflection(
      role: 'Auditor sistem informasi',
      prompt: 'Kasus audit akses sistem perpustakaan.',
      inspiration: 'Periksa siapa yang dapat mengubah data peminjaman.',
    ),
  ],
);

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Widget _app({double textScale = 1}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(textScale),
      disableAnimations: true,
    ),
    child: child!,
  ),
  home: const CourseLessonPreviewScreen(
    course: _course,
    lesson: _lesson,
    focusDurationMinutes: 15,
  ),
);
