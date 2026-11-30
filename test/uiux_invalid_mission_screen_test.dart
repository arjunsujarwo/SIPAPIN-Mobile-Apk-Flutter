import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/data/uiux_game_repository.dart';
import 'package:si_learning/features/games/domain/uiux_game_models.dart';
import 'package:si_learning/features/games/presentation/screens/uiux_case_study_screen.dart';
import 'package:si_learning/features/games/presentation/screens/uiux_user_flow_screen.dart';

class _Repo implements UiUxGameRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final entry in [
    (type: 'user_flow_builder', config: <String, dynamic>{'nodes': 'invalid'}),
    (type: 'ux_case_study', config: <String, dynamic>{'stages': 'invalid'}),
    (type: 'user_flow_builder', config: <String, dynamic>{}),
    (type: 'ux_case_study', config: <String, dynamic>{}),
  ]) {
    testWidgets('invalid ${entry.type} config shows actionable screen', (
      tester,
    ) async {
      final mission = UiUxMission.fromMap({
        'id': 'test',
        'title': 'Uji misi',
        'game_type': entry.type,
        'configuration': entry.config,
      });
      final repository = _Repo();
      await tester.pumpWidget(
        MaterialApp(
          home: entry.type == 'user_flow_builder'
              ? UiUxUserFlowScreen(mission: mission, repository: repository)
              : UiUxCaseStudyScreen(mission: mission, repository: repository),
        ),
      );
      await tester.pump();
      expect(find.textContaining('hubungi admin'), findsOneWidget);
      expect(find.text('Kembali'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
