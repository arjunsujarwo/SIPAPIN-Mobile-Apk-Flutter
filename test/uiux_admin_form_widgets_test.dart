import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/presentation/widgets/uiux_admin_form_widgets.dart';

void main() {
  testWidgets(
    'structured editor preserves existing rows and writes individual fields',
    (tester) async {
      final controller = TextEditingController(text: 'email|Email|email|true');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: UiUxStructuredRows(
                controller: controller,
                title: 'komponen',
                labels: const ['ID', 'Nama', 'Jenis', 'Wajib'],
                choices: const {
                  2: ['email', 'button'],
                  3: ['true', 'false'],
                },
              ),
            ),
          ),
        ),
      );
      expect(find.text('Email'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama'),
        'Alamat email',
      );
      expect(controller.text, 'email|Alamat email|email|true');
      await tester.ensureVisible(find.text('Tambah komponen'));
      await tester.tap(find.text('Tambah komponen'));
      await tester.pumpAndSettle();
      expect(controller.text.split('\n'), hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'order editor moves and removes entries without changing stored format',
    (tester) async {
      final source = TextEditingController(
        text: 'a|A|text|true\nb|B|text|true',
      );
      final order = TextEditingController(text: 'a\nb');
      addTearDown(source.dispose);
      addTearDown(order.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UiUxOrderEditor(controller: order, source: source),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Pindah ke bawah').first);
      await tester.pump();
      expect(order.text, 'b\na');
      await tester.tap(find.byTooltip('Hapus dari urutan').first);
      await tester.pump();
      expect(order.text, 'a');
      expect(tester.takeException(), isNull);
    },
  );
}
