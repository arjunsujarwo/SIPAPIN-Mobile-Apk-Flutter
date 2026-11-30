import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/courses/data/repositories/course_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('CourseRepository filters', () {
    test(
      'sends category together with search, status and pagination',
      () async {
        final client = _FakeSupabaseClient();
        final repository = CourseRepository(client);

        await repository.getCourses(
          search: 'Python',
          status: 'published',
          categoryId: ' category-1 ',
          page: 2,
          pageSize: 10,
        );

        expect(client.functions.functionName, 'manage-courses');
        expect(client.functions.payload, {
          'action': 'list_courses',
          'search': 'Python',
          'status': 'published',
          'category_id': 'category-1',
          'page': 2,
          'pageSize': 10,
        });
      },
    );

    test('omits an empty category when requesting all courses', () async {
      final client = _FakeSupabaseClient();
      final repository = CourseRepository(client);

      await repository.getCourses(categoryId: '   ');

      expect(client.functions.payload!.containsKey('category_id'), isFalse);
      expect(client.functions.payload!['status'], isEmpty);
      expect(client.functions.payload!['page'], 1);
    });

    for (final data in [
      null,
      'invalid',
      [null],
    ]) {
      test(
        'rejects malformed category lists instead of reporting none: $data',
        () async {
          final client = _FakeSupabaseClient()
            ..functions.responseData = {'data': data};
          final repository = CourseRepository(client);

          await expectLater(repository.getCategories(), throwsFormatException);
        },
      );
    }

    test('allows an empty category list returned by the server', () async {
      final repository = CourseRepository(_FakeSupabaseClient());

      expect(await repository.getCategories(), isEmpty);
    });
  });
}

class _FakeSupabaseClient implements SupabaseClient {
  @override
  final _FakeFunctionsClient functions = _FakeFunctionsClient();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFunctionsClient implements FunctionsClient {
  String? functionName;
  Map<String, dynamic>? payload;
  Map<String, dynamic> responseData = {'data': [], 'total': 0, 'totalPages': 0};

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #invoke) {
      functionName = invocation.positionalArguments.single as String;
      payload = Map<String, dynamic>.from(
        invocation.namedArguments[#body] as Map,
      );
      return Future<FunctionResponse>.value(
        FunctionResponse(status: 200, data: responseData),
      );
    }
    return super.noSuchMethod(invocation);
  }
}
