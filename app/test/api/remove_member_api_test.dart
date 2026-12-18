import 'package:choreban/api/choreban_api.dart';
import 'package:choreban/api/http_choreban_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/fixtures.dart';

void main() {
  final address = Uri.parse('http://choreban.home:8080');

  test('removing a Member sends DELETE for their id', () async {
    final requests = <String>[];
    final api = HttpChorebanApi(
      address,
      client: MockClient((request) async {
        requests.add('${request.method} ${request.url}');
        return http.Response('', 204);
      }),
    );

    await api.removeMember(3);

    expect(requests, ['DELETE http://choreban.home:8080/api/members/3']);
  });

  test('removing an unknown Member throws the server error', () async {
    final api = HttpChorebanApi(
      address,
      client: MockClient(
        (_) async => http.Response(readFixture('error.json'), 404),
      ),
    );

    await expectLater(
      api.removeMember(3),
      throwsA(
        isA<ChorebanApiException>().having((e) => e.statusCode, 'status', 404),
      ),
    );
  });
}
