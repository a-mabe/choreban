import 'dart:convert';

import 'package:choreban/api/choreban_api.dart';
import 'package:choreban/api/http_choreban_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/fixtures.dart';

void main() {
  final address = Uri.parse('http://choreban.home:8080');

  /// An HTTP client that records each request and answers with [response].
  (HttpChorebanApi, List<http.Request>) answering(http.Response response) {
    final sent = <http.Request>[];
    final api = HttpChorebanApi(
      address,
      client: MockClient((request) async {
        sent.add(request);
        return response;
      }),
    );
    return (api, sent);
  }

  test('an edit sends only the changed fields and parses the Chore', () async {
    final (api, sent) = answering(
      http.Response(readFixture('chore.json'), 200),
    );

    final chore = await api.editChore(
      7,
      const ChoreEdit(title: 'Take out the bins'),
    );

    expect(sent.single.method, 'PATCH');
    expect(sent.single.url, address.resolve('/api/chores/7'));
    expect(jsonDecode(sent.single.body), {'title': 'Take out the bins'});
    expect(chore.id, 7);
    expect(chore.notes, 'Blue bin goes out on Tuesdays.');
  });

  test('clearing the notes sends null for them', () async {
    final (api, sent) = answering(
      http.Response(readFixture('chore.json'), 200),
    );

    await api.editChore(7, const ChoreEdit(notes: ''));

    expect(jsonDecode(sent.single.body), {'notes': null});
  });

  test('a Due date is sent as a day only', () async {
    final (api, sent) = answering(
      http.Response(readFixture('chore_overdue.json'), 200),
    );

    final chore = await api.editChore(
      9,
      ChoreEdit(dueDate: FieldUpdate.set(DateTime(2026, 3, 4))),
    );

    expect(jsonDecode(sent.single.body), {'dueDate': '2026-03-04'});
    expect(chore.dueDate, DateTime(2026, 3, 14));
    expect(chore.overdue, isTrue);
  });

  test('clearing the Due date sends null for it', () async {
    final (api, sent) = answering(
      http.Response(readFixture('chore.json'), 200),
    );

    final chore = await api.editChore(
      7,
      const ChoreEdit(dueDate: FieldUpdate.clear()),
    );

    expect(jsonDecode(sent.single.body), {'dueDate': null});
    expect(chore.dueDate, isNull);
    expect(chore.overdue, isFalse);
  });

  test(
    'a rejected edit throws ChorebanApiException with its message',
    () async {
      final (api, _) = answering(http.Response(readFixture('error.json'), 400));

      await expectLater(
        api.editChore(7, const ChoreEdit(title: '')),
        throwsA(
          isA<ChorebanApiException>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.message, 'message', 'A Chore needs a title.'),
        ),
      );
    },
  );
}
