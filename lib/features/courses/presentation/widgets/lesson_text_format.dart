import 'dart:convert';

import 'package:flutter/material.dart';

/// Versioned representation preserves existing plain-text lessons unchanged.
class LessonTextFormat {
  const LessonTextFormat(
    this.text, {
    this.font = 'default',
    this.formatted = false,
  });

  static const _prefix = 'SIPAPIN_LESSON_V1:';
  final String text;
  final String font;
  final bool formatted;

  factory LessonTextFormat.decode(String value) {
    if (value.startsWith(_prefix)) {
      try {
        final data = jsonDecode(value.substring(_prefix.length));
        if (data is Map && data['text'] is String && data['font'] is String) {
          final font = data['font'] as String;
          return LessonTextFormat(
            data['text'] as String,
            font: const ['default', 'serif', 'monospace'].contains(font)
                ? font
                : 'default',
            formatted: true,
          );
        }
      } catch (_) {
        // Treat unknown or malformed content as ordinary text.
      }
    }
    return LessonTextFormat(value);
  }

  String encode() => !formatted && font == 'default'
      ? text
      : '$_prefix${jsonEncode({'text': text, 'font': font})}';

  TextSpan toSpan(TextStyle style) {
    final expression = RegExp(r'\*\*(.+?)\*\*|\*(.+?)\*', dotAll: true);
    final spans = <InlineSpan>[];
    var offset = 0;
    for (final match in expression.allMatches(text)) {
      if (match.start > offset)
        spans.add(TextSpan(text: text.substring(offset, match.start)));
      spans.add(
        TextSpan(
          text: match.group(1) ?? match.group(2),
          style: match.group(1) != null
              ? const TextStyle(fontWeight: FontWeight.bold)
              : const TextStyle(fontStyle: FontStyle.italic),
        ),
      );
      offset = match.end;
    }
    if (offset < text.length) spans.add(TextSpan(text: text.substring(offset)));
    return TextSpan(
      style: style.copyWith(fontFamily: font == 'default' ? null : font),
      children: spans,
    );
  }
}
