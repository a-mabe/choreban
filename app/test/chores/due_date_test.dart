import 'package:choreban/api/choreban_api.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_choreban_api.dart';

void main() {
  Future<void> openChore(WidgetTester tester, String title) async {
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
  }

  Future<void> pickDay(WidgetTester tester, String day) async {
    await tester.tap(find.text('Due date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(day));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  Future<Chore> onlyChore(FakeChorebanApi api) async =>
      (await api.getBoard()).columns.first.chores.single;

  testWidgets('giving a Chore a Due date saves it', (tester) async {
    final api = FakeChorebanApi();
    await api.createChore(title: 'Pay the electric bill');
    await pumpNativeApp(tester, api: api);

    await openChore(tester, 'Pay the electric bill');
    await pickDay(tester, '15');
    await save(tester);

    final now = DateTime.now();
    expect((await onlyChore(api)).dueDate, DateTime(now.year, now.month, 15));
  });

  testWidgets('changing the Due date shows the new day and saves it', (
    tester,
  ) async {
    final api = FakeChorebanApi(today: DateTime(2026, 3, 10));
    final chore = await api.createChore(title: 'Pay the electric bill');
    await api.editChore(
      chore.id,
      ChoreEdit(dueDate: FieldUpdate.set(DateTime(2026, 3, 14))),
    );
    await pumpNativeApp(tester, api: api);

    await openChore(tester, 'Pay the electric bill');
    expect(find.text('14 Mar 2026'), findsOneWidget);
    await pickDay(tester, '20');
    expect(find.text('20 Mar 2026'), findsOneWidget);
    await save(tester);

    expect((await onlyChore(api)).dueDate, DateTime(2026, 3, 20));
  });

  testWidgets('clearing the Due date saves the Chore without one', (
    tester,
  ) async {
    final api = FakeChorebanApi(today: DateTime(2026, 3, 10));
    final chore = await api.createChore(title: 'Pay the electric bill');
    await api.editChore(
      chore.id,
      ChoreEdit(dueDate: FieldUpdate.set(DateTime(2026, 3, 14))),
    );
    await pumpNativeApp(tester, api: api);

    await openChore(tester, 'Pay the electric bill');
    await tester.tap(find.byTooltip('Clear Due date'));
    await tester.pumpAndSettle();
    expect(find.text('None'), findsOneWidget);
    await save(tester);

    expect((await onlyChore(api)).dueDate, isNull);
  });

  testWidgets('cancelling the picker leaves the Due date unchanged', (
    tester,
  ) async {
    final api = FakeChorebanApi(today: DateTime(2026, 3, 10));
    final chore = await api.createChore(title: 'Pay the electric bill');
    await api.editChore(
      chore.id,
      ChoreEdit(dueDate: FieldUpdate.set(DateTime(2026, 3, 14))),
    );
    await pumpNativeApp(tester, api: api);

    await openChore(tester, 'Pay the electric bill');
    await tester.tap(find.text('Due date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await save(tester);

    expect(find.text('Edit Chore'), findsNothing);
    expect((await onlyChore(api)).dueDate, DateTime(2026, 3, 14));
  });
}
