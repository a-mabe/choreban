import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_choreban_api.dart';

void main() {
  Future<void> openAddChore(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Add Chore'));
    await tester.pumpAndSettle();
  }

  testWidgets('the Board shows each Chore title in the server order', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await api.createChore(title: 'Take out the bins');
    await api.createChore(title: 'Water the plants');

    await pumpNativeApp(tester, api: api);

    final newer = tester.getTopLeft(find.text('Water the plants')).dy;
    final older = tester.getTopLeft(find.text('Take out the bins')).dy;
    expect(newer, lessThan(older));
  });

  testWidgets('adding a Chore saves it and shows it at the top of To do', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await api.createChore(title: 'Older Chore');
    await pumpNativeApp(tester, api: api);

    await openAddChore(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Title'),
      'Clean the oven',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Notes'),
      'Use the gloves',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final todo = (await api.getBoard()).columns.first.chores;
    expect(todo.first.title, 'Clean the oven');
    expect(todo.first.notes, 'Use the gloves');
    expect(find.text('Save'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Clean the oven')).dy,
      lessThan(tester.getTopLeft(find.text('Older Chore')).dy),
    );
  });

  testWidgets('adding a Chore with a Due date saves the Due date', (
    tester,
  ) async {
    final api = FakeChorebanApi(today: DateTime(2026, 3, 10));
    await pumpNativeApp(tester, api: api);

    await openAddChore(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Title'),
      'Pay the electric bill',
    );
    await tester.tap(find.text('Due date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('14'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final chore = (await api.getBoard()).columns.first.chores.single;
    expect(chore.dueDate, DateTime(now.year, now.month, 14));
  });

  testWidgets('an empty title shows the error and saves nothing', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await pumpNativeApp(tester, api: api);

    await openAddChore(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Title'), '   ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('A Chore needs a title.'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    expect((await api.getBoard()).columns.first.chores, isEmpty);
  });

  testWidgets('an unreachable server while saving keeps the form open', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await pumpNativeApp(tester, api: api);

    await openAddChore(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Dishes');
    api.reachable = false;
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text("Can't reach the Household."), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    api.reachable = true;
    expect((await api.getBoard()).columns.first.chores, isEmpty);
  });
}
