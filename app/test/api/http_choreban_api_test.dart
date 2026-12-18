import 'dart:convert';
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

  /// A client whose server answers every request with [respond], and which
  /// records the requests it was sent in [sent].
  HttpChorebanApi answering(
    http.Response Function(http.Request request) respond, {
    List<http.Request>? sent,
  }) => HttpChorebanApi(
    address,
    client: MockClient((request) async {
      sent?.add(request);
      return respond(request);
    }),
  );

  test(
    'adding a Member posts the name and parses the member fixture',
    () async {
      final sent = <http.Request>[];
      final api = answering(
        (_) => http.Response(readFixture('member.json'), 201),
        sent: sent,
      );

      final member = await api.addMember('Sam');

      expect((member.id, member.name), (1, 'Sam'));
      expect(sent.single.method, 'POST');
      expect(sent.single.url, address.resolve('/api/members'));
      expect(jsonDecode(sent.single.body), {'name': 'Sam'});
    },
  );

  test(
    'renaming a Member patches the name and parses the member fixture',
    () async {
      final sent = <http.Request>[];
      final api = answering(
        (_) => http.Response(readFixture('member.json'), 200),
        sent: sent,
      );

      final member = await api.renameMember(1, 'Sam');

      expect((member.id, member.name), (1, 'Sam'));
      expect(sent.single.method, 'PATCH');
      expect(sent.single.url, address.resolve('/api/members/1'));
      expect(jsonDecode(sent.single.body), {'name': 'Sam'});
    },
  );

  test('a 404 error response is a ChorebanApiException too', () async {
    final api = answering(
      (_) => http.Response('{"error": "There\'s no such Member."}', 404),
    );

    await expectLater(
      api.renameMember(999, 'Sam'),
      throwsA(
        isA<ChorebanApiException>().having(
          (e) => e.statusCode,
          'statusCode',
          404,
        ),
      ),
    );
  });

  test(
    'a non-Choreban error page means the Household is unreachable',
    () async {
      final api = answering((_) => http.Response('<h1>Bad Gateway</h1>', 502));

      await expectLater(api.getMembers(), throwsA(isA<HouseholdUnreachable>()));
    },
  );

  test('parses the members fixture into current Members', () async {
    final api = serving(
      '/api/members',
      http.Response(readFixture('members.json'), 200),
    );

    final members = await api.getMembers();

    expect(members.map((m) => (m.id, m.name)), [(1, 'Sam'), (2, 'Alex')]);
  });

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

  test('parses a Board with Chores, keeping the server order', () async {
    final api = serving(
      '/api/board',
      http.Response(readFixture('board_with_chores.json'), 200),
    );

    final board = await api.getBoard();

    final todo = board.columns.first.chores;
    expect(todo.map((c) => c.title), ['Water the plants', 'Take out the bins']);
    final bins = todo[1];
    expect(bins.id, 7);
    expect(bins.notes, 'Blue bin goes out on Tuesdays.');
    expect(bins.column, ChoreColumn.todo);
    expect(bins.createdAt, DateTime.utc(2026, 3, 10, 16));
    expect(todo[0].notes, '');
    expect(bins.movedIntoDoneAt, isNull);
    final done = board.columns.last.chores.single;
    expect(done.title, 'Hoover the stairs');
    expect(done.movedIntoDoneAt, DateTime.utc(2026, 3, 10, 15, 30));
  });

  test(
    'creating a Chore posts its title and notes and parses the Chore',
    () async {
      late http.Request sent;
      final api = HttpChorebanApi(
        address,
        client: MockClient((request) async {
          sent = request;
          return http.Response(readFixture('chore.json'), 201);
        }),
      );

      final chore = await api.createChore(
        title: 'Take out the bins',
        notes: 'Blue bin goes out on Tuesdays.',
      );

      expect(sent.method, 'POST');
      expect(sent.url, address.resolve('/api/chores'));
      expect(jsonDecode(sent.body), {
        'title': 'Take out the bins',
        'notes': 'Blue bin goes out on Tuesdays.',
      });
      expect(chore.id, 7);
      expect(chore.title, 'Take out the bins');
      expect(chore.column, ChoreColumn.todo);
    },
  );

  test('creating a Chore with a Due date sends it as a day', () async {
    late http.Request sent;
    final api = HttpChorebanApi(
      address,
      client: MockClient((request) async {
        sent = request;
        return http.Response(readFixture('chore.json'), 201);
      }),
    );

    await api.createChore(
      title: 'Pay the electric bill',
      dueDate: DateTime(2026, 3, 14),
    );

    expect(jsonDecode(sent.body), {
      'title': 'Pay the electric bill',
      'notes': '',
      'dueDate': '2026-03-14',
    });
  });

  test(
    'an error response throws ChorebanApiException with its message',
    () async {
      final api = HttpChorebanApi(
        address,
        client: MockClient(
          (_) async => http.Response(readFixture('error.json'), 400),
        ),
      );

      await expectLater(
        api.createChore(title: ''),
        throwsA(
          isA<ChorebanApiException>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.message, 'message', 'A Chore needs a title.'),
        ),
      );
    },
  );

  test('a connection failure while creating means unreachable', () async {
    final api = HttpChorebanApi(
      address,
      client: MockClient((_) => throw const SocketException('no route')),
    );

    await expectLater(
      api.createChore(title: 'Dishes'),
      throwsA(isA<HouseholdUnreachable>()),
    );
  });

  test('moving a Chore posts the target column and parses the Chore', () async {
    late http.Request sent;
    final api = HttpChorebanApi(
      address,
      client: MockClient((request) async {
        sent = request;
        return http.Response(readFixture('chore_in_done.json'), 200);
      }),
    );

    final chore = await api.moveChore(6, to: ChoreColumn.done);

    expect(sent.method, 'POST');
    expect(sent.url, address.resolve('/api/chores/6/move'));
    expect(jsonDecode(sent.body), {'column': 'done'});
    expect(chore.id, 6);
    expect(chore.column, ChoreColumn.done);
    expect(chore.movedIntoDoneAt, DateTime.utc(2026, 3, 10, 15, 30));
  });

  test('dragging a Chore posts the column and the drop position', () async {
    late http.Request sent;
    final api = HttpChorebanApi(
      address,
      client: MockClient((request) async {
        sent = request;
        return http.Response(readFixture('chore_in_done.json'), 200);
      }),
    );

    final chore = await api.moveChore(6, to: ChoreColumn.done, position: 2);

    expect(sent.url, address.resolve('/api/chores/6/move'));
    expect(jsonDecode(sent.body), {'column': 'done', 'position': 2});
    expect(chore.column, ChoreColumn.done);
  });

  test('moving a Chore that is gone throws ChorebanApiException', () async {
    final api = HttpChorebanApi(
      address,
      client: MockClient(
        (_) async => http.Response(readFixture('error.json'), 404),
      ),
    );

    await expectLater(
      api.moveChore(99, to: ChoreColumn.doing),
      throwsA(
        isA<ChorebanApiException>().having((e) => e.statusCode, 'status', 404),
      ),
    );
  });
}
