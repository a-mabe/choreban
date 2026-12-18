import 'package:choreban/api/choreban_api.dart';
import 'package:choreban/api/http_choreban_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/fixtures.dart';

void main() {
  final address = Uri.parse('http://choreban.home:8080');

  test('deleting a Chore sends DELETE for its id', () async {
    final requests = <String>[];
    final api = HttpChorebanApi(
      address,
      client: MockClient((request) async {
        requests.add('${request.method} ${request.url}');
        return http.Response('', 204);
      }),
    );

    await api.deleteChore(7);

    expect(requests, ['DELETE http://choreban.home:8080/api/chores/7']);
  });

  test('deleting an unknown Chore throws the server error', () async {
    final api = HttpChorebanApi(
      address,
      client: MockClient(
        (_) async => http.Response(readFixture('error.json'), 404),
      ),
    );

    await expectLater(
      api.deleteChore(7),
      throwsA(
        isA<ChorebanApiException>().having((e) => e.statusCode, 'status', 404),
      ),
    );
  });
}
