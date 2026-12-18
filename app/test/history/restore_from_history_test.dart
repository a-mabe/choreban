import 'package:choreban/api/choreban_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_choreban_api.dart';

void main() {
  /// Adds a Chore, marks it done and sends it to the History.
  Future<Chore> finish(FakeChorebanApi api, String title) async {
    final chore = await api.createChore(title: title);
    await api.moveChore(chore.id, to: ChoreColumn.done);
    api.moveToHistory(chore.id);
    return chore;
  }

  Future<void> openHistory(WidgetTester tester) async {
    await tester.tap(find.byTooltip('History'));
    await tester.pumpAndSettle();
  }

  List<String> titles(List<Chore> chores) => [for (final c in chores) c.title];

  testWidgets('restoring a Chore takes it out of the History and puts it at '
      'the top of To do', (tester) async {
    final api = FakeChorebanApi();
    await finish(api, 'Bins');
    await finish(api, 'Dishes');
    await api.createChore(title: 'Plants');
    await pumpNativeApp(tester, api: api);
    await openHistory(tester);

    await tester.tap(find.byTooltip('Restore: Dishes'));
    await tester.pumpAndSettle();

    expect(find.text('Dishes'), findsNothing);
    expect(find.text('Bins'), findsOneWidget);
    expect(titles(await api.getHistory()), ['Bins']);
    final todo = (await api.getBoard()).columns.first;
    expect(titles(todo.chores), ['Dishes', 'Plants']);
    expect(todo.chores.first.movedIntoDoneAt, isNull);
  });

  testWidgets('the Board shows the restored Chore on the way back', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await finish(api, 'Dishes');
    await pumpNativeApp(tester, api: api);
    await openHistory(tester);
    await tester.tap(find.byTooltip('Restore: Dishes'));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Dishes'), findsOneWidget);
  });

  testWidgets('a Chore another Member already restored leaves the History '
      'with the server message', (tester) async {
    final api = FakeChorebanApi();
    final dishes = await finish(api, 'Dishes');
    await pumpNativeApp(tester, api: api);
    await openHistory(tester);
    await api.restoreChore(dishes.id);

    await tester.tap(find.byTooltip('Restore: Dishes'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        "That Chore isn't in the History, so there's nothing to restore.",
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('Restore: Dishes'), findsNothing);
  });

  testWidgets('restoring while the Household is unreachable says so and '
      'keeps the Chore', (tester) async {
    final api = FakeChorebanApi();
    await finish(api, 'Dishes');
    await pumpNativeApp(tester, api: api);
    await openHistory(tester);
    api.reachable = false;

    await tester.tap(find.byTooltip('Restore: Dishes'));
    await tester.pumpAndSettle();

    expect(find.text("Can't reach the Household."), findsOneWidget);
    api.reachable = true;
    expect(titles(await api.getHistory()), ['Dishes']);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  Finder deleteButtonOf(String title) => find.descendant(
    of: find.ancestor(of: find.text(title), matching: find.byType(Card)),
    matching: find.byTooltip('Delete Chore'),
  );

  testWidgets('deleting a Chore from the History asks first, then removes it '
      'for good', (tester) async {
    final api = FakeChorebanApi();
    await finish(api, 'Bins');
    await finish(api, 'Dishes');
    await pumpNativeApp(tester, api: api);
    await openHistory(tester);

    await tester.tap(deleteButtonOf('Dishes'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this Chore?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Dishes'), findsNothing);
    expect(find.text('Bins'), findsOneWidget);
    expect(titles(await api.getHistory()), ['Bins']);
    expect(titles((await api.getBoard()).columns.first.chores), isEmpty);
  });

  testWidgets('cancelling the delete keeps the Chore in the History', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await finish(api, 'Dishes');
    await pumpNativeApp(tester, api: api);
    await openHistory(tester);

    await tester.tap(deleteButtonOf('Dishes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Dishes'), findsOneWidget);
    expect(titles(await api.getHistory()), ['Dishes']);
  });

  testWidgets("restoring a Former Member's Chore brings it back with no "
      'Assignee', (tester) async {
    final api = FakeChorebanApi();
    final sam = await api.addMember('Sam');
    final bins = await api.createChore(title: 'Bins', assigneeId: sam.id);
    await api.moveChore(bins.id, to: ChoreColumn.done);
    api.moveToHistory(bins.id);
    await api.removeMember(sam.id);
    await pumpNativeApp(tester, api: api);
    await openHistory(tester);
    expect(find.text('Sam'), findsOneWidget);

    await tester.tap(find.byTooltip('Restore: Bins'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Bins'), findsOneWidget);
    expect(find.text('Sam'), findsNothing);
  });
}
