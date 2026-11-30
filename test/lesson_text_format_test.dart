import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/courses/presentation/widgets/lesson_text_format.dart';

void main() {
  test('legacy text remains unchanged', () {
    final content = LessonTextFormat.decode('Materi lama **tetap sama**');
    expect(content.formatted, isFalse);
    expect(content.encode(), 'Materi lama **tetap sama**');
  });

  test('formatted content survives storage and renders its styles', () {
    final stored = LessonTextFormat(
      'Penting **tebal** dan *miring*',
      font: 'serif',
      formatted: true,
    ).encode();
    final content = LessonTextFormat.decode(stored);
    final span = content.toSpan(const TextStyle());
    expect(content.font, 'serif');
    expect(span.style?.fontFamily, 'serif');
    final children = span.children!.cast<TextSpan>();
    expect(
      children.map((part) => part.text).join(),
      'Penting tebal dan miring',
    );
    expect(children[1].style?.fontWeight, FontWeight.bold);
    expect(children[3].style?.fontStyle, FontStyle.italic);
  });
}
