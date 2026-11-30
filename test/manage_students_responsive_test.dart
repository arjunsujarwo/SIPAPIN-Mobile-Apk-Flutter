import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:si_learning/core/widgets/admin_theme.dart';
import 'package:si_learning/features/users/data/repositories/student_list_repository.dart';
import 'package:si_learning/features/users/data/repositories/student_repository.dart';
import 'package:si_learning/features/users/presentation/providers/student_provider.dart';
import 'package:si_learning/features/users/presentation/screens/manage_students_screen.dart';

void main() {
  testWidgets('editing and deleting students require explicit actions', (tester) async {
    final listing = _FakeStudentListRepository();
    final provider = StudentProvider(_FakeStudentRepository(), listing);
    addTearDown(provider.dispose);
    await _mount(tester, provider, size: const Size(1400, 1200));
    final edit = find.byKey(const ValueKey('edit-student-student-1'));
    await tester.ensureVisible(edit);
    await tester.pumpAndSettle();
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('edit-student-name')), 'Alya Baru');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(listing.actions, ['edit:student-1:Alya Baru']);

    final delete = find.byKey(const ValueKey('delete-student-student-1'));
    await tester.ensureVisible(delete);
    await tester.pumpAndSettle();
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(find.textContaining('tidak dapat dibatalkan'), findsOneWidget);
    await tester.tap(find.text('Batal').last);
    await tester.pumpAndSettle();
    expect(listing.actions, hasLength(1));
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus pengguna').last);
    await tester.pumpAndSettle();
    expect(listing.actions.last, 'delete:student-1:null');
  });
  testWidgets(
    'reopened users page displays the search retained by its provider',
    (tester) async {
      final listing = _FakeStudentListRepository();
      final provider = StudentProvider(_FakeStudentRepository(), listing);
      addTearDown(provider.dispose);
      await provider.searchStudents('Alya');

      await _mount(tester, provider);

      final field = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.hintText == 'Cari berdasarkan NIM atau nama...',
      );
      await tester.scrollUntilVisible(
        field,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, 'Alya');
      expect(provider.searchQuery, 'Alya');
      expect(listing.searches, ['Alya', 'Alya']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('users page remains usable on a small phone with large text', (
    tester,
  ) async {
    final provider = StudentProvider(
      _FakeStudentRepository(),
      _FakeStudentListRepository(),
    );
    addTearDown(provider.dispose);
    await _mount(tester, provider, size: const Size(320, 740), textScale: 1.6);
    expect(tester.takeException(), isNull);

    final search = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.hintText == 'Cari berdasarkan NIM atau nama...',
    );
    await tester.scrollUntilVisible(
      search,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(search);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    await tester.enterText(search, 'Alya');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(provider.searchQuery, 'Alya');
    expect(tester.takeException(), isNull);
  });
}

Future<void> _mount(
  WidgetTester tester,
  StudentProvider provider, {
  Size size = const Size(430, 900),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetViewInsets);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: provider,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: AdminTheme(child: child!),
        ),
        home: const ManageStudentsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _FakeStudentListRepository implements StudentListRepository {
  final searches = <String>[];
  final actions = <String>[];

  @override
  Future<void> manageStudent({required String action, required String id, String? fullName}) async {
    actions.add('$action:$id:$fullName');
  }

  @override
  Future<Map<String, dynamic>> getStudents({
    String search = '',
    int page = 1,
    int pageSize = 20,
  }) async {
    searches.add(search);
    return {
      'students': [
        {
          'id': 'student-1',
          'nim': '20260001',
          'full_name': 'Alya Putri',
          'role': 'user',
          'account_status': 'active',
        },
      ],
      'total': 1,
      'page': page,
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeStudentRepository implements StudentRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
