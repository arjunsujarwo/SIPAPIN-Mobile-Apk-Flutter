import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/data/arena_quiz_repository.dart';
import 'package:si_learning/features/games/domain/arena_quiz.dart';
import 'package:si_learning/features/games/presentation/screens/arena_quiz_admin_screen.dart';

void main() {
  Future<void> open(
    WidgetTester tester,
    _FakeQuizRepository repository, {
    Size size = const Size(1200, 2000),
    double textScale = 1,
    String initialCategory = 'database',
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: ArenaQuizAdminScreen(
          repository: repository,
          initialCategory: initialCategory,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final category in ArenaQuizCategory.values.skip(1)) {
    testWidgets('opens ${category.id} directly from its admin arena', (
      tester,
    ) async {
      final repo = _FakeQuizRepository();
      await open(tester, repo, initialCategory: category.id);

      expect(repo.loadedCategories, [category.id]);
      expect(repo.questionsAdmin, isTrue);
      expect(repo.progressAdmin, isTrue);
      expect(find.text('Level 1: Tantangan ${category.id}'), findsOneWidget);
      expect(find.text('Level 1: Kunci utama'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('unknown initial category safely opens database authoring', (
    tester,
  ) async {
    final repo = _FakeQuizRepository();
    await open(tester, repo, initialCategory: 'unknown-arena');

    expect(repo.loadedCategories, ['database']);
    expect(find.text('Level 1: Kunci utama'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin switches between all five quiz categories', (
    tester,
  ) async {
    final repo = _FakeQuizRepository();
    await open(tester, repo);
    expect(repo.questionsAdmin, isTrue);
    expect(repo.progressAdmin, isTrue);
    expect(find.text('Level 1: Kunci utama'), findsOneWidget);
    for (final category in ArenaQuizCategory.values.skip(1)) {
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(category.title).last);
      await tester.pumpAndSettle();
      expect(repo.loadedCategories.last, category.id);
      expect(find.text('Level 1: Tantangan ${category.id}'), findsOneWidget);
    }
  });

  testWidgets('admin filters challenges by draft and search', (tester) async {
    final repo = _FakeQuizRepository();
    await open(tester, repo);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Draf'));
    await tester.pumpAndSettle();
    expect(find.text('Level 1: Kunci utama'), findsNothing);
    expect(find.text('Level 2: Relasi tabel'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'pencarian kosong');
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Tidak ada tantangan yang sesuai dengan pencarian atau filter.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('quiz list and editor work at 320 pixels with enlarged text', (
    tester,
  ) async {
    final repo = _FakeQuizRepository();
    await open(tester, repo, size: const Size(320, 800), textScale: 1.3);
    await tester.scrollUntilVisible(
      find.text('Level 1: Kunci utama'),
      180,
      scrollable: find
          .descendant(
            of: find.byType(NestedScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Level 1: Kunci utama'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _reveal(tester, find.text('Edit tantangan').first);
    await tester.tap(find.text('Edit tantangan').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _reveal(tester, _field('Judul tantangan'));
    await tester.enterText(_field('Judul tantangan'), 'Tantangan layar kecil');
    await _reveal(tester, _field('Skenario dan pertanyaan'));
    await tester.enterText(
      _field('Skenario dan pertanyaan'),
      'Bagaimana data pelanggan tetap unik?',
    );
    await _reveal(tester, _answer(2));
    await tester.tap(_answer(2));
    await _reveal(tester, _field('Pembahasan jawaban'));
    await tester.enterText(
      _field('Pembahasan jawaban'),
      'Pembahasan dapat diedit pada layar kecil.',
    );
    await tester.tap(find.text('Simpan tantangan'));
    await tester.pumpAndSettle();
    expect(repo.saved!.title, 'Tantangan layar kecil');
    expect(repo.saved!.correctIndex, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'hidden report failures do not interrupt challenges and can be retried',
    (tester) async {
      final repo = _FakeQuizRepository()..failProgress = true;
      await open(tester, repo);
      expect(find.text('Level 1: Kunci utama'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Progres siswa'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Operasi gagal.'), findsOneWidget);
      repo.failProgress = false;
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(find.text('Ayu'), findsOneWidget);
      expect(find.text('1 hasil penyelesaian'), findsOneWidget);
    },
  );

  testWidgets('failed saving preserves the editor and supports retry', (
    tester,
  ) async {
    final repo = _FakeQuizRepository()..failSave = true;
    await open(tester, repo);
    await _fillNewQuestion(tester);
    await tester.tap(_answer(2));
    await tester.tap(find.text('Simpan tantangan'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah tantangan topik'), findsOneWidget);
    expect(find.text('Skenario basis data'), findsOneWidget);
    expect(find.textContaining('Operasi gagal.'), findsOneWidget);
    repo.failSave = false;
    await tester.tap(find.text('Simpan tantangan'));
    await tester.pumpAndSettle();
    expect(repo.saved!.category, 'database');
    expect(repo.saved!.title, 'Skenario basis data');
    expect(repo.saved!.correctIndex, 1);
    expect(repo.saved!.level, 3);
    expect(repo.creating, isTrue);
    expect(find.text('Tambah tantangan topik'), findsNothing);
  });

  testWidgets('author must choose an answer and avoid duplicate choices', (
    tester,
  ) async {
    final repo = _FakeQuizRepository();
    await open(tester, repo);
    await _fillNewQuestion(tester);
    await tester.tap(find.text('Simpan tantangan'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih satu kunci jawaban yang valid.'), findsOneWidget);
    expect(repo.saved, isNull);
    await tester.ensureVisible(_field('Pilihan 2'));
    await tester.enterText(_field('Pilihan 2'), 'Jawaban 1');
    await tester.ensureVisible(_answer(1));
    await tester.tap(_answer(1));
    await tester.tap(find.text('Simpan tantangan'));
    await tester.pumpAndSettle();
    expect(find.text('Pilihan jawaban tidak boleh duplikat.'), findsOneWidget);
    expect(repo.saved, isNull);
  });

  testWidgets('saving disables duplicate submissions and dialog dismissal', (
    tester,
  ) async {
    final repo = _FakeQuizRepository()..pendingSave = Completer<void>();
    await open(tester, repo);
    await _fillNewQuestion(tester);
    await tester.tap(_answer(1));
    await tester.tap(find.text('Simpan tantangan'));
    await tester.pump();
    expect(repo.saveCalls, 1);
    expect(
      tester
          .widget<FilledButton>(
            find.byWidgetPredicate((w) => w is FilledButton),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Batal'))
          .onPressed,
      isNull,
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Tambah tantangan topik'), findsOneWidget);
    repo.pendingSave!.complete();
    await tester.pumpAndSettle();
    expect(repo.saveCalls, 1);
    expect(find.text('Tambah tantangan topik'), findsNothing);
  });

  testWidgets(
    'editing updates the existing question and preserves its category',
    (tester) async {
      final repo = _FakeQuizRepository();
      await open(tester, repo);
      await tester.tap(find.text('Edit tantangan').first);
      await tester.pumpAndSettle();
      await tester.enterText(
        _field('Judul tantangan'),
        'Kunci utama diperbarui',
      );
      await tester.tap(find.text('Simpan tantangan'));
      await tester.pumpAndSettle();
      expect(repo.saved!.id, 'one');
      expect(repo.saved!.category, 'database');
      expect(repo.saved!.title, 'Kunci utama diperbarui');
      expect(repo.creating, isFalse);
    },
  );

  testWidgets(
    'removing an earlier option preserves the intended correct answer',
    (tester) async {
      final repo = _FakeQuizRepository();
      await open(tester, repo);
      await _fillNewQuestion(tester);
      await tester.tap(_answer(3));
      await tester.tap(find.byTooltip('Hapus pilihan 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan tantangan'));
      await tester.pumpAndSettle();
      expect(repo.saved!.options, ['Jawaban 2', 'Jawaban 3', 'Jawaban 4']);
      expect(repo.saved!.correctIndex, 1);
    },
  );

  testWidgets('publication uses a status-only update', (tester) async {
    final repo = _FakeQuizRepository();
    await open(tester, repo);
    await tester.tap(find.text('Publikasikan'));
    await tester.pumpAndSettle();
    expect(repo.publicationId, 'two');
    expect(repo.publicationValue, isTrue);
    expect(repo.saved, isNull);
  });

  testWidgets('duplicate creates a draft with a new level and no old id', (
    tester,
  ) async {
    final repo = _FakeQuizRepository();
    await open(tester, repo);
    await tester.tap(find.byTooltip('Opsi tantangan Kunci utama'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Duplikasi sebagai draf'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan tantangan'));
    await tester.pumpAndSettle();
    expect(repo.creating, isTrue);
    expect(repo.saved!.id, isEmpty);
    expect(repo.saved!.title, 'Salinan Kunci utama');
    expect(repo.saved!.level, 3);
    expect(repo.saved!.published, isFalse);
  });

  testWidgets('delete is confirmed before removing a challenge', (
    tester,
  ) async {
    final repo = _FakeQuizRepository();
    await open(tester, repo);
    await tester.tap(find.byTooltip('Opsi tantangan Kunci utama'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus tantangan'));
    await tester.pumpAndSettle();
    expect(repo.deletedId, isNull);
    expect(
      find.textContaining('progres siswa akan dihapus permanen'),
      findsOneWidget,
    );
    await tester.tap(find.text('Hapus permanen'));
    await tester.pumpAndSettle();
    expect(repo.deletedId, 'one');
  });
}

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);
Finder _answer(int number) => find.byWidgetPredicate(
  (widget) =>
      widget is Checkbox &&
      widget.semanticLabel == 'Jawaban benar pilihan $number',
);

Future<void> _fillNewQuestion(WidgetTester tester) async {
  await tester.tap(find.text('Tambah tantangan'));
  await tester.pumpAndSettle();
  await tester.enterText(_field('Judul tantangan'), 'Skenario basis data');
  await tester.enterText(
    _field('Skenario dan pertanyaan'),
    'Apa pilihan paling tepat untuk menjaga integritas data?',
  );
  for (var number = 1; number <= 4; number++) {
    await tester.ensureVisible(_field('Pilihan $number'));
    await tester.enterText(_field('Pilihan $number'), 'Jawaban $number');
  }
  await tester.ensureVisible(_field('Pembahasan jawaban'));
  await tester.enterText(
    _field('Pembahasan jawaban'),
    'Integritas data dipastikan oleh aturan pada database.',
  );
  await tester.ensureVisible(_answer(1));
}

class _FakeQuizRepository implements ArenaQuizRepository {
  bool questionsAdmin = false,
      progressAdmin = false,
      failProgress = false,
      failSave = false,
      creating = false;
  final loadedCategories = <String>[];
  ArenaQuizQuestion? saved;
  Completer<void>? pendingSave;
  int saveCalls = 0;
  String? publicationId, deletedId;
  bool? publicationValue;

  @override
  Future<List<ArenaQuizQuestion>> questions(
    String category, {
    bool admin = false,
  }) async {
    loadedCategories.add(category);
    questionsAdmin = admin;
    return category == 'database'
        ? [
            _question('one', category, 'Kunci utama', 1, true),
            _question('two', category, 'Relasi tabel', 2, false),
          ]
        : [
            _question(
              'one-$category',
              category,
              'Tantangan $category',
              1,
              true,
            ),
          ];
  }

  @override
  Future<List<ArenaQuizProgress>> progress(
    String category, {
    bool admin = false,
  }) async {
    progressAdmin = admin;
    if (failProgress) throw StateError('Offline');
    return [
      ArenaQuizProgress(
        userId: 'student-one',
        questionId: 'one',
        completedAt: DateTime.utc(2026, 10, 25),
        xpAwarded: 20,
        playerName: 'Ayu',
        questionTitle: 'Kunci utama',
        category: category,
      ),
    ];
  }

  @override
  Future<void> saveQuestion(
    ArenaQuizQuestion question, {
    bool creating = false,
  }) async {
    saveCalls++;
    if (failSave) throw StateError('Offline');
    if (pendingSave != null) {
      await pendingSave!.future;
    }
    saved = question;
    this.creating = creating;
  }

  @override
  Future<void> setPublished(String id, bool published) async {
    publicationId = id;
    publicationValue = published;
  }

  @override
  Future<void> deleteQuestion(String id) async {
    deletedId = id;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ArenaQuizQuestion _question(
  String id,
  String category,
  String title,
  int level,
  bool published,
) => ArenaQuizQuestion(
  id: id,
  category: category,
  title: title,
  prompt: 'Pilih aturan yang menjaga integritas data.',
  options: const ['Primary key', 'Menghapus seluruh tabel'],
  correctIndex: 0,
  explanation: 'Primary key mengidentifikasi setiap baris secara unik.',
  level: level,
  xp: 20,
  published: published,
);
