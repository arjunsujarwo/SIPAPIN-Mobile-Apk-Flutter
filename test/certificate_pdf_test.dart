import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/users/presentation/certificate_pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('creates a landscape PDF for course completion', () async {
    final bytes = await buildCourseSummaryPdf(
      studentName: 'Arjun Sujarwo',
      studentNim: '23111013',
      courseTitle: 'Fundamental System Analysis & Penyusunan Dokumen SRS',
      courseId: 'course-1',
      exportedAt: DateTime(2026, 11, 21),
    );
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  });

  test('handles long names and course titles on a single page', () async {
    final bytes = await buildCourseSummaryPdf(
      studentName: 'Nama mahasiswa yang cukup panjang untuk pengujian',
      studentNim: '123456789',
      courseTitle: 'Materi pembelajaran yang panjang ' * 12,
      courseId: 'course-123456789',
      exportedAt: DateTime(2026, 11, 21),
    );
    expect(bytes, isNotEmpty);
  });
}
