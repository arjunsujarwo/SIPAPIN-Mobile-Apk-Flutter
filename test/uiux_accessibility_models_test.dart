import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/domain/uiux_accessibility_models.dart';

void main() {
  test('valid accessibility tasks preserve slider and toggle values', () {
    final config = UiUxAccessibilityConfig.fromMap(_configuration());

    expect(config.validationError, isNull);
    expect(config.tasks.first.currentValue, 2.1);
    expect(config.tasks.first.targetValue, 4.5);
    expect(config.tasks.last.expectedEnabled, isTrue);
    expect(
      UiUxAccessibilityTask.fromMap(config.tasks.first.toMap()).toMap(),
      config.tasks.first.toMap(),
    );
  });

  for (final field in [
    'current_value',
    'target_value',
    'min_value',
    'max_value',
  ]) {
    test('rejects malformed slider $field with a format error', () {
      final configuration = _configuration();
      (configuration['tasks'] as List).first[field] = 'invalid';

      expect(
        () => UiUxAccessibilityConfig.fromMap(configuration),
        throwsFormatException,
      );
    });

    for (final value in [
      double.nan,
      double.infinity,
      double.negativeInfinity,
    ]) {
      test('rejects non-finite slider $field = $value', () {
        final configuration = _configuration();
        (configuration['tasks'] as List).first[field] = value;

        expect(
          UiUxAccessibilityConfig.fromMap(configuration).validationError,
          isNotNull,
        );
      });
    }
  }

  for (final fields in <Map<String, double>>[
    {'min_value': 7, 'max_value': 1},
    {'min_value': 1, 'max_value': 1},
    {'min_value': -double.maxFinite, 'max_value': double.maxFinite},
    {'current_value': 0},
    {'current_value': 8},
    {'target_value': 0},
    {'target_value': 8},
  ]) {
    test('rejects unsafe or unreachable slider values $fields', () {
      final configuration = _configuration();
      ((configuration['tasks'] as List).first as Map).addAll(fields);

      expect(
        UiUxAccessibilityConfig.fromMap(configuration).validationError,
        isNotNull,
      );
    });
  }

  test('accepts slider range boundaries', () {
    final configuration = _configuration();
    final task = (configuration['tasks'] as List).first;
    task['current_value'] = 1;
    task['target_value'] = 7;

    expect(
      UiUxAccessibilityConfig.fromMap(configuration).validationError,
      isNull,
    );
  });

  test('malformed collection shapes produce actionable format errors', () {
    for (final malformed in <Map<String, dynamic>>[
      {..._configuration(), 'tasks': 'invalid'},
      {
        ..._configuration(),
        'tasks': [42],
      },
      {
        ..._configuration(),
        'tasks': [
          <dynamic, dynamic>{42: 'invalid'},
        ],
      },
      {..._configuration(), 'instruction': 42},
      {..._configuration(), 'screen_title': false},
    ]) {
      expect(
        () => UiUxAccessibilityConfig.fromMap(malformed),
        throwsFormatException,
      );
    }
  });

  test('missing task type cannot silently become a toggle', () {
    final configuration = _configuration();
    ((configuration['tasks'] as List).first as Map).remove('type');

    expect(
      UiUxAccessibilityConfig.fromMap(configuration).validationError,
      isNotNull,
    );
  });
}

Map<String, dynamic> _configuration() => {
  'instruction': 'Perbaiki kontras dan label aksesibilitas.',
  'screen_title': 'Form masuk',
  'tasks': [
    {
      'id': 'contrast',
      'title': 'Kontras teks',
      'description': 'Tingkatkan kontras teks.',
      'type': 'slider',
      'current_value': 2.1,
      'target_value': 4.5,
      'min_value': 1,
      'max_value': 7,
      'unit': ':1',
    },
    {
      'id': 'labels',
      'title': 'Label input',
      'type': 'toggle',
      'enabled': false,
      'expected_enabled': true,
    },
  ],
};
