import 'package:choreban/api/choreban_api.dart';
import 'package:choreban/api/http_choreban_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/fixtures.dart';

void main() {
  final address = Uri.parse('http://choreban.home:8080');

  test('restoring a Chore posts to its restore path and parses the Chore '
      'back in To do', () async {
    final requests = <String>[];
    final api = HttpChorebanApi(
      address,
      client: MockClient((request) async {
        requests.add('${request.method} ${request.url}');
        return http.Response(readFixture('chore.json'), 200);
      }),
    );

    final restored = await api.restoreChore(7);

    expect(requests, ['POST http://choreban.home:8080/api/history/7/restore']);
    expect(restored.id, 7);
    expect(restored.column, ChoreColumn.todo);
    expect(restored.movedIntoDoneAt, isNull);
  });

  test(
    'restoring a Chore not in the History throws the server error',
    () async {
      final api = HttpChorebanApi(
        address,
        client: MockClient(
          (_) async => http.Response(readFixture('error.json'), 409),
        ),
      );

      await expectLater(
        api.restoreChore(7),
        throwsA(
          isA<ChorebanApiException>().having(
            (e) => e.statusCode,
            'status',
            409,
          ),
        ),
      );
    },
  );
}
