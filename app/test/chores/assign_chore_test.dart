import 'package:choreban/api/choreban_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_choreban_api.dart';

void main() {
  Finder picker() => find.byKey(const Key('assignee-picker'));

  /// Opens the Assignee picker and picks [option].
  Future<void> pick(WidgetTester tester, String option) async {
    await tester.tap(picker());
    await tester.pumpAndSettle();
    await tester.tap(find.text(option).last);
    await tester.pumpAndSettle();
  }

  /// The options the open Assignee picker offers, in order. (The closed
  /// picker also builds its selected option, hence the set.)
  List<String> options(WidgetTester tester) => {
    for (final item in tester.widgetList<DropdownMenuItem<int?>>(
      find.byType(DropdownMenuItem<int?>),
    ))
      (item.child as Text).data!,
  }.toList();

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
  }

  Future<Chore> onlyChore(FakeChorebanApi api) async =>
      (await api.getBoard()).columns.first.chores.single;

  testWidgets("the Board shows each Chore's Assignee name", (tester) async {
    final api = FakeChorebanApi();
    final sam = await api.addMember('Sam');
    await api.createChore(title: 'Take out the bins', assigneeId: sam.id);
    await api.createChore(title: 'Water the plants');

    await pumpNativeApp(tester, api: api);

    expect(find.text('Sam'), findsOneWidget);
  });

  testWidgets('renaming a Member renames them on their Chores', (tester) async {
    final api = FakeChorebanApi();
    final sam = await api.addMember('Sam');
    await api.createChore(title: 'Take out the bins', assigneeId: sam.id);
    await api.createChore(title: 'Hoover the stairs', assigneeId: sam.id);
    await pumpNativeApp(tester, api: api);

    await tester.tap(find.byTooltip('Members'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sam'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Samantha');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Samantha'), findsNWidgets(2));
    expect(find.text('Sam'), findsNothing);
  });

  testWidgets('the picker offers "No Assignee" and the current Members', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await api.addMember('Sam');
    await api.addMember('Alex');
    await pumpNativeApp(tester, api: api);

    await tester.tap(find.byTooltip('Add Chore'));
    await tester.pumpAndSettle();
    expect(find.text('No Assignee'), findsOneWidget);
    await tester.tap(picker());
    await tester.pumpAndSettle();

    expect(options(tester), ['No Assignee', 'Sam', 'Alex']);
  });

  testWidgets('adding a Chore with an Assignee assigns it', (tester) async {
    final api = FakeChorebanApi();
    await api.addMember('Sam');
    await api.addMember('Alex');
    await pumpNativeApp(tester, api: api);

    await tester.tap(find.byTooltip('Add Chore'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Title'),
      'Clean the oven',
    );
    await pick(tester, 'Alex');
    await save(tester);

    expect((await onlyChore(api)).assignee?.name, 'Alex');
    expect(find.text('Alex'), findsOneWidget);
  });

  testWidgets('adding a Chore without picking leaves it unassigned', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await api.addMember('Sam');
    await pumpNativeApp(tester, api: api);

    await tester.tap(find.byTooltip('Add Chore'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Dishes');
    await save(tester);

    expect((await onlyChore(api)).assignee, isNull);
  });

  testWidgets('the editor shows the Assignee and can change it', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    final sam = await api.addMember('Sam');
    await api.addMember('Alex');
    await api.createChore(title: 'Take out the bins', assigneeId: sam.id);
    await pumpNativeApp(tester, api: api);

    await tester.tap(find.text('Take out the bins'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: picker(), matching: find.text('Sam')),
      findsOneWidget,
    );
    await pick(tester, 'Alex');
    await save(tester);

    expect((await onlyChore(api)).assignee?.name, 'Alex');
  });

  testWidgets('picking "No Assignee" in the editor clears the Assignee', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    final sam = await api.addMember('Sam');
    await api.createChore(title: 'Take out the bins', assigneeId: sam.id);
    await pumpNativeApp(tester, api: api);

    await tester.tap(find.text('Take out the bins'));
    await tester.pumpAndSettle();
    await pick(tester, 'No Assignee');
    await save(tester);

    expect((await onlyChore(api)).assignee, isNull);
    expect(find.text('Sam'), findsNothing);
  });

  testWidgets("saving a new title keeps another Member's newer Assignee", (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await api.addMember('Sam');
    final alex = await api.addMember('Alex');
    final chore = await api.createChore(title: 'Take out the bins');
    await pumpNativeApp(tester, api: api);

    await tester.tap(find.text('Take out the bins'));
    await tester.pumpAndSettle();
    // Meanwhile, another Member takes the Chore on another device.
    await api.editChore(
      chore.id,
      ChoreEdit(assignee: FieldUpdate.set(alex.id)),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Title'),
      'Take out the recycling',
    );
    await save(tester);

    final saved = await onlyChore(api);
    expect(saved.title, 'Take out the recycling');
    expect(saved.assignee?.name, 'Alex');
  });

  /// The options the open Assignee picker lets a Member choose.
  List<String> choices(WidgetTester tester) => {
    for (final item in tester.widgetList<DropdownMenuItem<int?>>(
      find.byType(DropdownMenuItem<int?>),
    ))
      if (item.enabled) (item.child as Text).data!,
  }.toList();

  testWidgets('a Former Member shows as "(left)" on their Done Chore but is '
      'not offered', (tester) async {
    final api = FakeChorebanApi();
    final sam = await api.addMember('Sam');
    await api.addMember('Alex');
    final mop = await api.createChore(title: 'Mop', assigneeId: sam.id);
    await api.moveChore(mop.id, to: ChoreColumn.done);
    await api.removeMember(sam.id);
    await pumpNativeApp(tester, api: api);

    await tester.tap(find.text('Mop'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: picker(), matching: find.text('Sam (left)')),
      findsOneWidget,
    );
    await tester.tap(picker());
    await tester.pumpAndSettle();
    expect(choices(tester), ['No Assignee', 'Alex']);
    await tester.tap(find.text('Sam (left)').last, warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.tapAt(Offset.zero); // close the menu if it's still open
    await tester.pumpAndSettle();
    await save(tester);

    final done = (await api.getBoard()).columns.last.chores.single;
    expect(done.assignee?.name, 'Sam');
  });

  testWidgets('a Former Member is not offered for other Chores', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    final sam = await api.addMember('Sam');
    await api.addMember('Alex');
    final mop = await api.createChore(title: 'Mop', assigneeId: sam.id);
    await api.moveChore(mop.id, to: ChoreColumn.done);
    await api.createChore(title: 'Bins');
    await api.removeMember(sam.id);
    await pumpNativeApp(tester, api: api);

    await tester.tap(find.text('Bins'));
    await tester.pumpAndSettle();
    await tester.tap(picker());
    await tester.pumpAndSettle();

    expect(options(tester), ['No Assignee', 'Alex']);
  });
}
