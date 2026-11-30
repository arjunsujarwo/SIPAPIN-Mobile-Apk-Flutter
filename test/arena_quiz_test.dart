import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/domain/arena_quiz.dart';

ArenaQuizQuestion question({
  String category = 'database',
  String title = 'Pilih query yang tepat',
  String prompt = 'Query mana yang menampilkan semua data pelanggan?',
  List<String> options = const [
    'SELECT * FROM pelanggan',
    'DELETE FROM pelanggan',
  ],
  int? correctIndex = 0,
  String explanation = 'SELECT membaca baris tanpa menghapus data.',
  int level = 1,
  int xp = 20,
}) => ArenaQuizQuestion(
  id: 'question-1',
  category: category,
  title: title,
  prompt: prompt,
  options: options,
  correctIndex: correctIndex,
  explanation: explanation,
  level: level,
  xp: xp,
  published: true,
);

void main() {
  test(
    'the five arena categories have stable distinct IDs and complete copy',
    () {
      expect(ArenaQuizCategory.values.map((category) => category.id).toSet(), {
        'database',
        'uiux',
        'analyst',
        'security',
        'analytics',
      });
      for (final category in ArenaQuizCategory.values) {
        expect(ArenaQuizCategory.fromId(category.id), same(category));
        expect(category.title, isNotEmpty);
        expect(category.subtitle, isNotEmpty);
        expect(category.description, isNotEmpty);
        expect(question(category: category.id).validationError, isNull);
      }
      expect(ArenaQuizCategory.fromId('unknown'), isNull);
    },
  );

  test(
    'authoring validates trimmed text and serializes normalized strings',
    () {
      final value = question(
        title: '  Judul soal  ',
        prompt: '  Skenario soal\nbaris kedua  ',
        options: ['  Benar  ', '  Salah  '],
        explanation: '  Pembahasan  ',
      );
      expect(value.validationError, isNull);
      expect(value.toMap(), {
        'category': 'database',
        'title': 'Judul soal',
        'prompt': 'Skenario soal\nbaris kedua',
        'options': ['Benar', 'Salah'],
        'correct_index': 0,
        'explanation': 'Pembahasan',
        'level_number': 1,
        'xp_reward': 20,
        'is_published': true,
      });
      expect(value.toMap(), isNot(contains('id')));
    },
  );

  test('title and scenario reject blank, short, and oversized input', () {
    for (final title in ['', '  ', 'ab', 'x' * 121]) {
      expect(question(title: title).validationError, isNotNull);
    }
    for (final prompt in ['', '  ', 'ab', 'x' * 4001]) {
      expect(question(prompt: prompt).validationError, isNotNull);
    }
    expect(
      question(title: 'x' * 120, prompt: 'x' * 4000).validationError,
      isNull,
    );
    expect(question(title: 'abc', prompt: 'abc').validationError, isNull);
  });

  test('requires two to six nonblank options with bounded length', () {
    for (final options in <List<String>>[
      [],
      ['One'],
      List.generate(7, (index) => 'Choice $index'),
      ['One', '  '],
      ['One', 'x' * 501],
    ]) {
      expect(question(options: options).validationError, isNotNull);
    }
    expect(question(options: ['One', 'x' * 500]).validationError, isNull);
    expect(
      question(
        options: List.generate(6, (index) => 'Choice $index'),
      ).validationError,
      isNull,
    );
  });

  test(
    'duplicates compare trimmed text while preserving case distinctions',
    () {
      expect(
        question(options: [' One ', 'One']).validationError,
        contains('duplikat'),
      );
      expect(question(options: ['Table', 'table']).validationError, isNull);
    },
  );

  test('authoring requires a key that points to an existing option', () {
    for (final answer in <int?>[null, -1, 2, 100]) {
      expect(question(correctIndex: answer).validationError, isNotNull);
    }
    expect(question(correctIndex: 1).validationError, isNull);
    expect(
      question(
        options: List.generate(6, (index) => 'Choice $index'),
        correctIndex: 5,
      ).validationError,
      isNull,
    );
  });

  test('checks category, explanation, level, and reward boundaries', () {
    for (final value in [
      question(category: 'unknown'),
      question(explanation: 'x' * 2001),
      question(level: 0),
      question(level: 10000),
      question(xp: -1),
      question(xp: 1001),
    ]) {
      expect(value.validationError, isNotNull);
    }
    expect(
      question(explanation: 'x' * 2000, level: 9999, xp: 1000).validationError,
      isNull,
    );
    expect(question(explanation: '', level: 1, xp: 0).validationError, isNull);
  });

  test('admin database mapping roundtrips answer, options, and visibility', () {
    final original = question(correctIndex: 1, xp: 45);
    final loaded = ArenaQuizQuestion.fromMap({
      'id': original.id,
      ...original.toMap(),
    });

    expect(loaded.id, original.id);
    expect(loaded.category, original.category);
    expect(loaded.title, original.title);
    expect(loaded.prompt, original.prompt);
    expect(loaded.options, original.options);
    expect(loaded.correctIndex, 1);
    expect(loaded.explanation, original.explanation);
    expect(loaded.xp, 45);
    expect(loaded.published, isTrue);
    expect(loaded.validationError, isNull);
  });

  test('student safe listing parses without an answer or explanation', () {
    final map = {'id': 'question-1', ...question().toMap()}
      ..remove('correct_index')
      ..remove('explanation');
    final loaded = ArenaQuizQuestion.fromMap(map);

    expect(loaded.options.length, 2);
    expect(loaded.correctIndex, isNull);
    expect(loaded.explanation, isEmpty);
    // This is authoring-only validation; redacted listing data is intentional.
    expect(loaded.validationError, contains('kunci jawaban'));
  });

  test('progress parses server snapshots and optional report labels', () {
    final completedAt = DateTime.utc(2026, 10, 25, 12, 30);
    final progress = ArenaQuizProgress.fromMap({
      'user_id': 'student-1',
      'question_id': 'question-1',
      'completed_at': completedAt.toIso8601String(),
      'xp_awarded': 40,
      'player_name': 'Siswa',
      'question_title': 'Judul soal',
      'category': 'database',
    });
    expect(progress.userId, 'student-1');
    expect(progress.questionId, 'question-1');
    expect(progress.completedAt, completedAt);
    expect(progress.xpAwarded, 40);
    expect(progress.playerName, 'Siswa');
    expect(progress.questionTitle, 'Judul soal');
    expect(progress.category, 'database');

    final anonymousLabels = ArenaQuizProgress.fromMap({
      'user_id': 'student-1',
      'question_id': 'question-1',
      'completed_at': completedAt.toIso8601String(),
      'xp_awarded': 40,
    });
    expect(anonymousLabels.playerName, isEmpty);
    expect(anonymousLabels.questionTitle, isEmpty);
    expect(anonymousLabels.category, isEmpty);
  });
}
