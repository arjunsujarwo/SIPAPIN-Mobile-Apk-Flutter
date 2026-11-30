import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/core/errors/user_error_message.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('distinguishes connection and timeout failures', () {
    expect(
      userErrorMessage(const SocketException('secret host')),
      contains('Periksa internet'),
    );
    expect(
      userErrorMessage(TimeoutException('private details')),
      contains('terlalu lama'),
    );
    expect(
      userErrorMessage(const SocketException('secret host')),
      isNot(contains('secret host')),
    );
  });
  test('distinguishes session, database, conflict, and storage errors', () {
    expect(
      userErrorMessage(
        const PostgrestException(message: 'denied', code: '42501'),
      ),
      contains('Masuk kembali'),
    );
    expect(
      userErrorMessage(
        const PostgrestException(message: 'sql details', code: '42P01'),
      ),
      contains('layanan data'),
    );
    expect(
      userErrorMessage(
        const PostgrestException(message: 'duplicate', code: '23505'),
      ),
      contains('sudah digunakan'),
    );
    expect(
      userErrorMessage(const StorageException('private', statusCode: '413')),
      contains('terlalu besar'),
    );
    expect(
      userErrorMessage(
        const PostgrestException(message: 'sql details', code: '42P01'),
      ),
      isNot(contains('sql details')),
    );
  });
  test('validation failures provide an actionable message', () {
    final result = userErrorMessage(
      const PostgrestException(message: 'check details', code: '23514'),
    );
    expect(result, contains('Periksa isian'));
    expect(result, isNot(contains('check details')));
  });
  test(
    'unknown failures do not assert a connection problem or expose internals',
    () {
      final message = userErrorMessage(StateError('internal secret'));
      expect(message, contains('hubungi admin'));
      expect(message, isNot(contains('koneksi')));
      expect(message, isNot(contains('internal secret')));
    },
  );
}
