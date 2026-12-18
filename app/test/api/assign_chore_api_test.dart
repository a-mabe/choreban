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

  test('parses a Chore with an Assignee and one without', () async {
    final (withAssignee, _) = answering(
      http.Response(readFixture('chore_with_assignee.json'), 200),
    );
    final (without, _) = answering(
      http.Response(readFixture('chore.json'), 200),
    );

    final assigned = await withAssignee.editChore(7, const ChoreEdit());
    final unassigned = await without.editChore(7, const ChoreEdit());

    expect(assigned.assignee?.id, 2);
    expect(assigned.assignee?.name, 'Sam');
    expect(unassigned.assignee, isNull);
  });

  test("the Board fixture gives each Chore's Assignee or none", () async {
    final (api, _) = answering(
      http.Response(readFixture('board_with_chores.json'), 200),
    );

    final board = await api.getBoard();

    final [plants, bins] = board.columns.first.chores;
    expect(plants.assignee, isNull);
    expect(bins.assignee?.name, 'Sam');
    expect(board.columns.last.chores.single.assignee, isNull);
  });

  test('creating a Chore with an Assignee sends their id', () async {
    final (api, sent) = answering(
      http.Response(readFixture('chore_with_assignee.json'), 201),
    );

    final chore = await api.createChore(
      title: 'Take out the bins',
      assigneeId: 2,
    );

    expect(jsonDecode(sent.single.body), {
      'title': 'Take out the bins',
      'notes': '',
      'assigneeId': 2,
    });
    expect(chore.assignee?.name, 'Sam');
  });

  test('an edit can set the Assignee or clear it', () async {
    final (api, sent) = answering(
      http.Response(readFixture('chore.json'), 200),
    );

    await api.editChore(7, const ChoreEdit(assignee: FieldUpdate.set(2)));
    await api.editChore(7, const ChoreEdit(assignee: FieldUpdate.clear()));
    await api.editChore(7, const ChoreEdit(title: 'Bins'));

    expect(jsonDecode(sent[0].body), {'assigneeId': 2});
    expect(jsonDecode(sent[1].body), {'assigneeId': null});
    expect(jsonDecode(sent[2].body), {'title': 'Bins'});
  });

  test('ChoreEdit is empty only when nothing is set', () {
    expect(const ChoreEdit().isEmpty, isTrue);
    expect(const ChoreEdit(assignee: FieldUpdate.clear()).isEmpty, isFalse);
  });
}
