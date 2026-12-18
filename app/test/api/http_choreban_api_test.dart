import 'dart:io';

import 'package:choreban/api/choreban_api.dart';
import 'package:choreban/api/http_choreban_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/fixtures.dart';

void main() {
  final address = Uri.parse('http://choreban.home:8080');

  HttpChorebanApi serving(String path, http.Response response) =>
      HttpChorebanApi(
        address,
        client: MockClient((request) async {
          if (request.method == 'GET' && request.url == address.resolve(path)) {
            return response;
          }
          return http.Response('{"error": "not found"}', 404);
        }),
      );

  test('parses the board fixture into the three columns in order', () async {
    final api = serving(
      '/api/board',
      http.Response(readFixture('board.json'), 200),
    );

    final board = await api.getBoard();

    expect(board.columns.map((c) => c.column), [
      ChoreColumn.todo,
      ChoreColumn.doing,
      ChoreColumn.done,
    ]);
    expect(board.columns.every((c) => c.chores.isEmpty), isTrue);
  });

  test('health check succeeds when the server answers ok', () async {
    final api = serving('/api/health', http.Response('{"status": "ok"}', 200));

    await expectLater(api.checkHealth(), completes);
  });

  test(
    'health check fails when the address is not a Choreban server',
    () async {
      final api = serving('/elsewhere', http.Response('', 200));

      await expectLater(
        api.checkHealth(),
        throwsA(isA<HouseholdUnreachable>()),
      );
    },
  );

  test('a connection failure means the Household is unreachable', () async {
    final api = HttpChorebanApi(
      address,
      client: MockClient((_) => throw const SocketException('no route')),
    );

    await expectLater(api.getBoard(), throwsA(isA<HouseholdUnreachable>()));
  });
}
