import 'package:choreban/api/choreban_api.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_choreban_api.dart';

void main() {
  /// The titles in [column] on the fake's Board, top first.
  Future<List<String>> titlesIn(FakeChorebanApi api, ChoreColumn column) async {
    final board = await api.getBoard();
    return [
      for (final c
          in board.columns.firstWhere((c) => c.column == column).chores)
        c.title,
    ];
  }

  Future<Chore> choreIn(
    FakeChorebanApi api,
    String title,
    ChoreColumn column,
  ) async {
    final c = await api.createChore(title: title);
    if (column != ChoreColumn.todo) await api.moveChore(c.id, to: column);
    return c;
  }

  Future<void> openMoveMenu(WidgetTester tester, String title) async {
    await tester.tap(find.byTooltip('Move: $title'));
    await tester.pumpAndSettle();
  }

  testWidgets('a Chore in Done can be moved back to the top of To do', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await choreIn(api, 'Bins', ChoreColumn.done);
    await choreIn(api, 'Dishes', ChoreColumn.todo);
    await pumpNativeApp(tester, api: api);

    await openMoveMenu(tester, 'Bins');
    await tester.tap(find.text('Move to To do'));
    await tester.pumpAndSettle();

    expect(await titlesIn(api, ChoreColumn.todo), ['Bins', 'Dishes']);
    expect(await titlesIn(api, ChoreColumn.done), isEmpty);
  });

  testWidgets('a Chore in Doing can be moved back to To do', (tester) async {
    final api = FakeChorebanApi();
    await choreIn(api, 'Bins', ChoreColumn.doing);
    await pumpNativeApp(tester, api: api);

    await openMoveMenu(tester, 'Bins');
    await tester.tap(find.text('Move to To do'));
    await tester.pumpAndSettle();

    expect(await titlesIn(api, ChoreColumn.todo), ['Bins']);
    expect(await titlesIn(api, ChoreColumn.doing), isEmpty);
  });

  testWidgets('the Move menu offers only the other two columns', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await choreIn(api, 'Bins', ChoreColumn.doing);
    await pumpNativeApp(tester, api: api);

    await openMoveMenu(tester, 'Bins');

    expect(find.text('Move to To do'), findsOneWidget);
    expect(find.text('Move to Done'), findsOneWidget);
    expect(find.text('Move to Doing'), findsNothing);
  });

  testWidgets('with a mouse, a Chore drags straight away, no long press', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await choreIn(api, 'Bins', ChoreColumn.done);
    await choreIn(api, 'Dishes', ChoreColumn.todo);
    await pumpNativeApp(tester, api: api);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Bins')),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.text('Dishes')));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(await titlesIn(api, ChoreColumn.todo), ['Bins', 'Dishes']);
    expect(await titlesIn(api, ChoreColumn.done), isEmpty);
  });

  testWidgets('with a mouse, clicking a Chore still opens the editor', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await choreIn(api, 'Bins', ChoreColumn.todo);
    await pumpNativeApp(tester, api: api);

    await tester.tap(find.text('Bins'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsWidgets);
    expect(find.text('Move: Bins'), findsNothing);
  });
}
