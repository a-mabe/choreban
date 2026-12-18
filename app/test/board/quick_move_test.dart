import 'package:choreban/api/choreban_api.dart';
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

  /// Whether [title] is shown under the [column] header on screen.
  void expectShownIn(WidgetTester tester, String title, ChoreColumn column) {
    final x = tester.getCenter(find.text(title)).dx;
    final headers = {
      for (final c in ChoreColumn.values)
        c: tester.getCenter(find.text(c.label)).dx,
    };
    final nearest = headers.entries.reduce(
      (a, b) => (a.value - x).abs() <= (b.value - x).abs() ? a : b,
    );
    expect(nearest.key, column, reason: '$title should be in ${column.label}');
  }

  testWidgets('Start moves a Chore from To do to the top of Doing', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    final dishes = await api.createChore(title: 'Dishes');
    await api.moveChore(dishes.id, to: ChoreColumn.doing);
    await api.createChore(title: 'Bins');
    await pumpNativeApp(tester, api: api);

    await tester.tap(find.byTooltip('Start: Bins'));
    await tester.pumpAndSettle();

    expect(await titlesIn(api, ChoreColumn.doing), ['Bins', 'Dishes']);
    expect(await titlesIn(api, ChoreColumn.todo), isEmpty);
    expectShownIn(tester, 'Bins', ChoreColumn.doing);
    expect(
      tester.getTopLeft(find.text('Bins')).dy,
      lessThan(tester.getTopLeft(find.text('Dishes')).dy),
    );
  });

  testWidgets('Mark done moves a Chore from Doing to the top of Done', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    final bins = await api.createChore(title: 'Bins');
    await api.moveChore(bins.id, to: ChoreColumn.doing);
    await pumpNativeApp(tester, api: api);

    await tester.tap(find.byTooltip('Mark done: Bins'));
    await tester.pumpAndSettle();

    expect(await titlesIn(api, ChoreColumn.done), ['Bins']);
    expectShownIn(tester, 'Bins', ChoreColumn.done);
  });

  testWidgets('each column offers only the move to the next column', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await api.createChore(title: 'Waiting');
    final going = await api.createChore(title: 'Going');
    await api.moveChore(going.id, to: ChoreColumn.doing);
    final finished = await api.createChore(title: 'Finished');
    await api.moveChore(finished.id, to: ChoreColumn.done);
    await pumpNativeApp(tester, api: api);

    expect(find.byTooltip('Start: Waiting'), findsOneWidget);
    expect(find.byTooltip('Mark done: Waiting'), findsNothing);
    expect(find.byTooltip('Mark done: Going'), findsOneWidget);
    expect(find.byTooltip('Start: Going'), findsNothing);
    expect(find.byTooltip('Start: Finished'), findsNothing);
    expect(find.byTooltip('Mark done: Finished'), findsNothing);
  });

  testWidgets('a failed move shows the error and reloads the Board', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    final bins = await api.createChore(title: 'Bins');
    await pumpNativeApp(tester, api: api);
    await api.deleteChore(bins.id); // say, from another Member's phone

    await tester.tap(find.byTooltip('Start: Bins'));
    await tester.pumpAndSettle();

    expect(find.text("There's no such Chore."), findsOneWidget);
    expect(find.text('Bins'), findsNothing);
  });
}
