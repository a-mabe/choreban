import 'package:flutter/material.dart';
import 'package:choreban/api/choreban_api.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_choreban_api.dart';

void main() {
  Future<void> openMembers(WidgetTester tester, FakeChorebanApi api) async {
    await pumpNativeApp(tester, api: api);
    await tester.tap(find.byTooltip('Members'));
    await tester.pumpAndSettle();
  }

  testWidgets('removes a Member after confirming', (tester) async {
    final api = FakeChorebanApi();
    await api.addMember('Sam');
    await api.addMember('Alex');
    await openMembers(tester, api);

    await tester.tap(find.byTooltip('Remove Sam'));
    await tester.pumpAndSettle();
    expect(find.text('Remove Sam?'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    expect(find.text('Sam'), findsNothing);
    expect(find.text('Alex'), findsOneWidget);
    expect((await api.getMembers()).map((m) => m.name), ['Alex']);
  });

  testWidgets('cancelling keeps the Member', (tester) async {
    final api = FakeChorebanApi();
    await api.addMember('Sam');
    await openMembers(tester, api);

    await tester.tap(find.byTooltip('Remove Sam'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Sam'), findsOneWidget);
    expect((await api.getMembers()).map((m) => m.name), ['Sam']);
  });

  testWidgets('removing a Member unassigns their To do Chores on the Board, '
      'but Done Chores keep their name', (tester) async {
    final api = FakeChorebanApi();
    final sam = await api.addMember('Sam');
    await api.createChore(title: 'Bins', assigneeId: sam.id);
    final mop = await api.createChore(title: 'Mop', assigneeId: sam.id);
    await api.moveChore(mop.id, to: ChoreColumn.done);
    await openMembers(tester, api);

    await tester.tap(find.byTooltip('Remove Sam'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Only the Chore in Done still names Sam.
    expect(find.text('Bins'), findsOneWidget);
    expect(find.text('Sam'), findsOneWidget);
    final mopCard = find.ancestor(
      of: find.text('Mop'),
      matching: find.byType(Card),
    );
    expect(
      find.descendant(of: mopCard, matching: find.text('Sam')),
      findsOneWidget,
    );
  });
}
