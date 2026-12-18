import 'package:choreban/api/choreban_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_choreban_api.dart';

void main() {
  Future<void> openChore(WidgetTester tester, String title) async {
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
  }

  Future<Chore> onlyChore(FakeChorebanApi api) async =>
      (await api.getBoard()).columns.first.chores.single;

  testWidgets('opening a Chore shows its title and notes', (tester) async {
    final api = FakeChorebanApi();
    await api.createChore(title: 'Water the plants', notes: 'Not the cactus');
    await pumpNativeApp(tester, api: api);

    await openChore(tester, 'Water the plants');

    expect(find.text('Edit Chore'), findsOneWidget);
    expect(
      tester.widget<TextField>(field('Title')).controller!.text,
      'Water the plants',
    );
    expect(
      tester.widget<TextField>(field('Notes')).controller!.text,
      'Not the cactus',
    );
  });

  testWidgets(
    'saving a new title closes the editor and shows it on the Board',
    (tester) async {
      final api = FakeChorebanApi();
      await api.createChore(title: 'Water the plants', notes: 'Not the cactus');
      await pumpNativeApp(tester, api: api);

      await openChore(tester, 'Water the plants');
      await tester.enterText(field('Title'), 'Water the house plants');
      await save(tester);

      expect(find.text('Edit Chore'), findsNothing);
      expect(find.text('Water the house plants'), findsOneWidget);
      final chore = await onlyChore(api);
      expect(chore.title, 'Water the house plants');
      expect(chore.notes, 'Not the cactus');
    },
  );

  testWidgets('emptying the notes clears them', (tester) async {
    final api = FakeChorebanApi();
    await api.createChore(title: 'Water the plants', notes: 'Not the cactus');
    await pumpNativeApp(tester, api: api);

    await openChore(tester, 'Water the plants');
    await tester.enterText(field('Notes'), '');
    await save(tester);

    expect((await onlyChore(api)).notes, '');
  });

  testWidgets("saving only new notes keeps another Member's newer title", (
    tester,
  ) async {
    final api = FakeChorebanApi();
    final chore = await api.createChore(title: 'Water the plants');
    await pumpNativeApp(tester, api: api);

    await openChore(tester, 'Water the plants');
    // Meanwhile, another Member renames the Chore on another device.
    await api.editChore(chore.id, const ChoreEdit(title: 'Water the garden'));
    await tester.enterText(field('Notes'), 'Use the rain water');
    await save(tester);

    final saved = await onlyChore(api);
    expect(saved.title, 'Water the garden');
    expect(saved.notes, 'Use the rain water');
  });

  testWidgets('an empty title shows the error and changes nothing', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await api.createChore(title: 'Water the plants');
    await pumpNativeApp(tester, api: api);

    await openChore(tester, 'Water the plants');
    await tester.enterText(field('Title'), '  ');
    await save(tester);

    expect(find.text('A Chore needs a title.'), findsOneWidget);
    expect(find.text('Edit Chore'), findsOneWidget);
    expect((await onlyChore(api)).title, 'Water the plants');
  });

  testWidgets('an unreachable server while saving keeps the editor open', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await api.createChore(title: 'Water the plants');
    await pumpNativeApp(tester, api: api);

    await openChore(tester, 'Water the plants');
    await tester.enterText(field('Title'), 'Water the garden');
    api.reachable = false;
    await save(tester);

    expect(find.text("Can't reach the Household."), findsOneWidget);
    expect(find.text('Edit Chore'), findsOneWidget);
    api.reachable = true;
    expect((await onlyChore(api)).title, 'Water the plants');
  });
}
