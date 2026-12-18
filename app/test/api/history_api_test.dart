import 'package:choreban/api/choreban_api.dart';
import 'package:choreban/api/http_choreban_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/fixtures.dart';

void main() {
  final address = Uri.parse('http://choreban.home:8080');

  HttpChorebanApi servingHistory(String fixture) => HttpChorebanApi(
    address,
    client: MockClient((request) async {
      if (request.method == 'GET' &&
          request.url == address.resolve('/api/history')) {
        return http.Response(readFixture(fixture), 200);
      }
      return http.Response('{"error": "not found"}', 404);
    }),
  );

  test('getHistory parses the history fixture, newest first', () async {
    final history = await servingHistory('history.json').getHistory();

    expect(
      [for (final c in history) c.title],
      ['Take out the bins', 'Hoover the stairs'],
    );
    final bins = history.first;
    expect(bins.notes, 'Blue bin goes out on Tuesdays.');
    expect(bins.column, ChoreColumn.done);
    expect(bins.movedIntoDoneAt, DateTime.utc(2026, 3, 3, 18, 30));
    expect(bins.dueDate, DateTime(2026, 3, 3));
    expect(bins.assignee?.name, 'Sam');
    expect(history.last.dueDate, isNull);
    expect(history.last.assignee, isNull);
  });

  test('getHistory parses the empty history fixture', () async {
    expect(await servingHistory('history_empty.json').getHistory(), isEmpty);
  });
}
