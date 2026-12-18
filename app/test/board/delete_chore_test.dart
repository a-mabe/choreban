import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_choreban_api.dart';

void main() {
  /// Opens the Chore in the editor and taps Delete there.
  Future<void> askToDelete(WidgetTester tester, String title) async {
    await tester.tap(find.widgetWithText(Card, title));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete Chore'));
    await tester.pumpAndSettle();
  }

  testWidgets('confirming deletes the Chore and it leaves the Board', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await api.createChore(title: 'Take out the bins');
    await api.createChore(title: 'Water the plants');
    await pumpNativeApp(tester, api: api);

    await askToDelete(tester, 'Take out the bins');
    expect(find.text('Delete this Chore?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Chore'), findsNothing);
    final todo = (await api.getBoard()).columns.first.chores;
    expect(todo.map((c) => c.title), ['Water the plants']);
    expect(find.text('Take out the bins'), findsNothing);
    expect(find.text('Water the plants'), findsOneWidget);
  });

  testWidgets('cancelling keeps the Chore', (tester) async {
    final api = FakeChorebanApi();
    await api.createChore(title: 'Take out the bins');
    await pumpNativeApp(tester, api: api);

    await askToDelete(tester, 'Take out the bins');
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Delete this Chore?'), findsNothing);
    expect(find.text('Edit Chore'), findsOneWidget);
    final todo = (await api.getBoard()).columns.first.chores;
    expect(todo.map((c) => c.title), ['Take out the bins']);
  });

  testWidgets('an unreachable Household keeps the Chore and says so', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await api.createChore(title: 'Take out the bins');
    await pumpNativeApp(tester, api: api);

    await askToDelete(tester, 'Take out the bins');
    api.reachable = false;
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text("Can't reach the Household."), findsOneWidget);
    api.reachable = true;
    final todo = (await api.getBoard()).columns.first.chores;
    expect(todo.map((c) => c.title), ['Take out the bins']);
  });
}
