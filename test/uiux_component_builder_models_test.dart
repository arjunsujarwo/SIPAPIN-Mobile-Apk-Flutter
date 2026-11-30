import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/games/domain/uiux_component_builder_models.dart';

Map<String, dynamic> _validMap() => {
  'instruction': 'Susun form login.',
  'screen_title': 'Masuk',
  'components': [
    {'id': 'email', 'label': 'Email', 'type': 'email', 'required': true},
    {'id': 'login', 'label': 'Masuk', 'type': 'button', 'required': true},
    {'id': 'help', 'label': 'Bantuan', 'type': 'link', 'required': false},
  ],
  'correct_order': ['email', 'login'],
};

void main() {
  test('valid configuration roundtrips with optional library components', () {
    final config = UiUxComponentBuilderConfig.fromMap(_validMap());

    expect(config.validationError, isNull);
    expect(config.components.last.required, isFalse);
    expect(config.correctOrder, ['email', 'login']);
    expect(
      UiUxComponentBuilderConfig.fromMap(config.toMap()).toMap(),
      config.toMap(),
    );
  });

  test('rejects repeated answer IDs that cannot be placed twice', () {
    final config = UiUxComponentBuilderConfig.fromMap({
      ..._validMap(),
      'correct_order': ['email', 'email', 'login'],
    });

    expect(config.validationError, contains('duplikat'));
  });

  test('rejects duplicate library IDs and unknown answer IDs', () {
    final duplicate = _validMap();
    (duplicate['components'] as List).add({
      'id': 'email',
      'label': 'Email lain',
      'type': 'email',
      'required': false,
    });

    expect(
      UiUxComponentBuilderConfig.fromMap(duplicate).validationError,
      contains('duplikat'),
    );
    expect(
      UiUxComponentBuilderConfig.fromMap({
        ..._validMap(),
        'correct_order': ['unknown'],
      }).validationError,
      contains('tidak dikenal'),
    );
  });

  for (final field in ['id', 'label', 'type']) {
    test('rejects blank component $field', () {
      final map = _validMap();
      (map['components'] as List).first[field] = '  ';

      expect(
        UiUxComponentBuilderConfig.fromMap(map).validationError,
        isNotNull,
      );
    });
  }

  test('keeps blank answer IDs visible to validation', () {
    expect(
      UiUxComponentBuilderConfig.fromMap({
        ..._validMap(),
        'correct_order': ['email', '', 'login'],
      }).validationError,
      isNotNull,
    );
  });

  test('missing component type is rejected instead of becoming generic', () {
    final map = _validMap();
    ((map['components'] as List).first as Map).remove('type');

    expect(
      UiUxComponentBuilderConfig.fromMap(map).validationError,
      contains('Type'),
    );
  });

  test('malformed collection shapes produce actionable format errors', () {
    for (final malformed in <Map<String, dynamic>>[
      {..._validMap(), 'components': 'email'},
      {
        ..._validMap(),
        'components': [42],
      },
      {
        ..._validMap(),
        'components': [
          <dynamic, dynamic>{42: 'invalid key'},
        ],
      },
      {..._validMap(), 'correct_order': 'email,login'},
      {
        ..._validMap(),
        'correct_order': ['email', null],
      },
      {..._validMap(), 'instruction': 42},
      {..._validMap(), 'screen_title': false},
    ]) {
      expect(
        () => UiUxComponentBuilderConfig.fromMap(malformed),
        throwsFormatException,
      );
    }
  });

  test('malformed component values are not silently converted to text', () {
    for (final field in ['id', 'label', 'type', 'required']) {
      final map = _validMap();
      (map['components'] as List).first[field] = 42;

      expect(
        () => UiUxComponentBuilderConfig.fromMap(map),
        throwsFormatException,
      );
    }
  });
}
