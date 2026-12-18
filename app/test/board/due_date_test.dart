import 'package:choreban/api/choreban_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_choreban_api.dart';

void main() {
  /// The Card on the Board showing the Chore titled [title].
  Finder card(String title) =>
      find.ancestor(of: find.text(title), matching: find.byType(Card));

  Future<void> giveDueDate(
    FakeChorebanApi api,
    String title,
    DateTime day,
  ) async {
    final chore = (await api.getBoard()).columns
        .expand((c) => c.chores)
        .firstWhere((c) => c.title == title);
    await api.editChore(chore.id, ChoreEdit(dueDate: FieldUpdate.set(day)));
  }

  testWidgets('the Board shows each Chore\'s Due date', (tester) async {
    final api = FakeChorebanApi(today: DateTime(2026, 3, 10));
    await api.createChore(title: 'Pay the electric bill');
    await api.createChore(title: 'Water the plants');
    await giveDueDate(api, 'Pay the electric bill', DateTime(2026, 3, 14));
    await pumpNativeApp(tester, api: api);

    expect(
      find.descendant(
        of: card('Pay the electric bill'),
        matching: find.text('Due Sat, Mar 14'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: card('Water the plants'),
        matching: find.textContaining('Due'),
      ),
      findsNothing,
    );
  });

  testWidgets('Overdue Chores are highlighted; others are not', (tester) async {
    final api = FakeChorebanApi(today: DateTime(2026, 3, 10));
    await api.createChore(title: 'Pay the electric bill');
    await api.createChore(title: 'Return library books');
    await api.createChore(title: 'Water the plants');
    await giveDueDate(api, 'Pay the electric bill', DateTime(2026, 3, 9));
    await giveDueDate(api, 'Return library books', DateTime(2026, 3, 10));
    await pumpNativeApp(tester, api: api);

    Finder overdueIn(String title) =>
        find.descendant(of: card(title), matching: find.text('Overdue'));
    expect(overdueIn('Pay the electric bill'), findsOneWidget);
    expect(overdueIn('Return library books'), findsNothing);
    expect(overdueIn('Water the plants'), findsNothing);
    final errorColor = Theme.of(
      tester.element(find.text('Pay the electric bill')),
    ).colorScheme.errorContainer;
    expect(
      tester.widget<Card>(card('Pay the electric bill')).color,
      errorColor,
    );
    expect(
      tester.widget<Card>(card('Return library books')).color,
      isNot(errorColor),
    );
  });

  testWidgets('a Chore in Done is never highlighted as Overdue', (
    tester,
  ) async {
    final api = FakeChorebanApi(today: DateTime(2026, 3, 10));
    final chore = await api.createChore(title: 'Pay the electric bill');
    await giveDueDate(api, 'Pay the electric bill', DateTime(2026, 3, 1));
    await api.moveChore(chore.id, to: ChoreColumn.done);
    await pumpNativeApp(tester, api: api);

    expect(find.text('Overdue'), findsNothing);
  });
}
