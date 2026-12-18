import 'package:choreban/api/choreban_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_choreban_api.dart';

void main() {
  /// Adds a Chore, marks it done and sends it to the History.
  Future<Chore> finish(
    FakeChorebanApi api,
    String title, {
    String notes = '',
  }) async {
    final chore = await api.createChore(title: title, notes: notes);
    final done = await api.moveChore(chore.id, to: ChoreColumn.done);
    api.moveToHistory(chore.id);
    return done;
  }

  Future<void> openHistory(WidgetTester tester) async {
    await tester.tap(find.byTooltip('History'));
    await tester.pumpAndSettle();
  }

  testWidgets('the History is reached from the Board and lists its Chores '
      'newest first', (tester) async {
    final api = FakeChorebanApi();
    await finish(api, 'Bins');
    await finish(api, 'Dishes', notes: 'And the pans');
    await api.createChore(title: 'Plants');
    await pumpNativeApp(tester, api: api);

    await openHistory(tester);

    expect(find.text('History'), findsOneWidget);
    expect(find.text('Plants'), findsNothing);
    expect(find.text('And the pans'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Dishes')).dy,
      lessThan(tester.getTopLeft(find.text('Bins')).dy),
    );
  });

  testWidgets('each History Chore shows when it was finished', (tester) async {
    final api = FakeChorebanApi();
    final dishes = await finish(api, 'Dishes');
    await pumpNativeApp(tester, api: api);

    await openHistory(tester);

    final at = dishes.movedIntoDoneAt!.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    expect(
      find.text('Finished ${at.day} ${months[at.month - 1]} ${at.year}'),
      findsOneWidget,
    );
  });

  testWidgets('an empty History says so', (tester) async {
    final api = FakeChorebanApi();
    await pumpNativeApp(tester, api: api);

    await openHistory(tester);

    expect(find.text('Nothing in the History yet.'), findsOneWidget);
  });

  testWidgets('the History shows the unreachable error, with a retry', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await finish(api, 'Dishes');
    await pumpNativeApp(tester, api: api);
    api.reachable = false;

    await openHistory(tester);
    expect(find.text("Can't reach the Household"), findsOneWidget);

    api.reachable = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Dishes'), findsOneWidget);
  });

  testWidgets('an error loading the History shows the server\'s message, '
      'and retry reloads', (tester) async {
    final api = FakeChorebanApi();
    await finish(api, 'Dishes');
    await pumpNativeApp(tester, api: api);
    api.loadError = const ChorebanApiException(
      500,
      'could not load the History',
    );

    await openHistory(tester);
    expect(find.text('could not load the History'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    api.loadError = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('could not load the History'), findsNothing);
    expect(find.text('Dishes'), findsOneWidget);
  });

  testWidgets('each History Chore shows its Due date and Assignee, a Former '
      'Member included', (tester) async {
    final api = FakeChorebanApi();
    final sam = await api.addMember('Sam');
    final bins = await api.createChore(title: 'Bins', assigneeId: sam.id);
    await api.editChore(
      bins.id,
      ChoreEdit(dueDate: FieldUpdate.set(DateTime(2026, 3, 3))),
    );
    await api.moveChore(bins.id, to: ChoreColumn.done);
    api.moveToHistory(bins.id);
    await finish(api, 'Dishes');
    await api.removeMember(sam.id);
    await pumpNativeApp(tester, api: api);

    await openHistory(tester);

    expect(find.text('Due 3 Mar 2026'), findsOneWidget);
    expect(find.text('Sam'), findsOneWidget);
  });
}
