import 'package:choreban/api/choreban_api.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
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

  /// Long-presses the Chore titled [title] and drags it to [to].
  Future<void> dragChore(WidgetTester tester, String title, Offset to) async {
    final gesture = await tester.startGesture(
      tester.getCenter(find.text(title)),
    );
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    await gesture.moveTo(to);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  /// A point in [column], well below its last Chore.
  Offset belowTheChoresIn(WidgetTester tester, ChoreColumn column) {
    final header = tester.getCenter(find.text(column.label));
    return Offset(header.dx, tester.getSize(find.byType(Scaffold)).height - 40);
  }

  /// Seeds the fake so [column] holds [titles], top first.
  Future<void> seed(
    FakeChorebanApi api,
    ChoreColumn column,
    List<String> titles,
  ) async {
    for (final title in titles.reversed) {
      final c = await api.createChore(title: title);
      if (column != ChoreColumn.todo) await api.moveChore(c.id, to: column);
    }
  }

  testWidgets('dropping a Chore on a Chore in another column puts it there', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await seed(api, ChoreColumn.done, ['Dishes', 'Hoover']);
    await seed(api, ChoreColumn.todo, ['Bins']);
    await pumpNativeApp(tester, api: api);

    await dragChore(tester, 'Bins', tester.getCenter(find.text('Hoover')));

    expect(await titlesIn(api, ChoreColumn.done), ['Dishes', 'Bins', 'Hoover']);
    expect(await titlesIn(api, ChoreColumn.todo), isEmpty);
    expect(
      tester.getTopLeft(find.text('Bins')).dy,
      lessThan(tester.getTopLeft(find.text('Hoover')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Bins')).dx,
      tester.getTopLeft(find.text('Hoover')).dx,
    );
  });

  testWidgets(
    'dropping a Chore below a column\'s Chores puts it at the bottom',
    (tester) async {
      final api = FakeChorebanApi();
      await seed(api, ChoreColumn.doing, ['Dishes', 'Hoover']);
      await seed(api, ChoreColumn.done, ['Bins']);
      await pumpNativeApp(tester, api: api);

      await dragChore(
        tester,
        'Bins',
        belowTheChoresIn(tester, ChoreColumn.doing),
      );

      expect(await titlesIn(api, ChoreColumn.doing), [
        'Dishes',
        'Hoover',
        'Bins',
      ]);
      expect(await titlesIn(api, ChoreColumn.done), isEmpty);
    },
  );

  testWidgets('a Chore can be dropped into an empty column', (tester) async {
    final api = FakeChorebanApi();
    await seed(api, ChoreColumn.doing, ['Bins']);
    await pumpNativeApp(tester, api: api);

    await dragChore(tester, 'Bins', belowTheChoresIn(tester, ChoreColumn.todo));

    expect(await titlesIn(api, ChoreColumn.todo), ['Bins']);
  });

  testWidgets(
    'dragging a Chore down its column puts it below the Chore it is dropped on',
    (tester) async {
      final api = FakeChorebanApi();
      await seed(api, ChoreColumn.todo, ['Bins', 'Dishes', 'Hoover']);
      await pumpNativeApp(tester, api: api);

      await dragChore(tester, 'Bins', tester.getCenter(find.text('Dishes')));

      expect(await titlesIn(api, ChoreColumn.todo), [
        'Dishes',
        'Bins',
        'Hoover',
      ]);
    },
  );

  testWidgets(
    'dragging a Chore up its column puts it above the Chore it is dropped on',
    (tester) async {
      final api = FakeChorebanApi();
      await seed(api, ChoreColumn.todo, ['Bins', 'Dishes', 'Hoover']);
      await pumpNativeApp(tester, api: api);

      await dragChore(tester, 'Hoover', tester.getCenter(find.text('Bins')));

      expect(await titlesIn(api, ChoreColumn.todo), [
        'Hoover',
        'Bins',
        'Dishes',
      ]);
    },
  );

  testWidgets('reordering within Done skips History Chores and keeps '
      'moved-into-Done-at', (tester) async {
    final api = FakeChorebanApi();
    await seed(api, ChoreColumn.done, ['Dishes', 'Old', 'Bins', 'Hoover']);
    final old = (await api.getBoard()).columns.last.chores[1];
    api.moveToHistory(old.id);
    final before = {
      for (final c in (await api.getBoard()).columns.last.chores)
        c.title: c.movedIntoDoneAt,
    };
    await pumpNativeApp(tester, api: api);

    await dragChore(tester, 'Dishes', tester.getCenter(find.text('Bins')));

    expect(await titlesIn(api, ChoreColumn.done), ['Bins', 'Dishes', 'Hoover']);
    final after = (await api.getBoard()).columns.last.chores;
    for (final c in after) {
      expect(c.movedIntoDoneAt, before[c.title], reason: c.title);
    }
    expect(
      tester.getTopLeft(find.text('Bins')).dy,
      lessThan(tester.getTopLeft(find.text('Dishes')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Dishes')).dy,
      lessThan(tester.getTopLeft(find.text('Hoover')).dy),
    );
    expect(find.text('Old'), findsNothing);
  });

  testWidgets('a Chore dragged to the bottom of its own column stays there', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await seed(api, ChoreColumn.doing, ['Bins', 'Dishes', 'Hoover']);
    await pumpNativeApp(tester, api: api);

    await dragChore(
      tester,
      'Bins',
      belowTheChoresIn(tester, ChoreColumn.doing),
    );

    expect(await titlesIn(api, ChoreColumn.doing), [
      'Dishes',
      'Hoover',
      'Bins',
    ]);
  });

  testWidgets('a quick drag does not move the Chore or open the editor', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await seed(api, ChoreColumn.todo, ['Bins']);
    await seed(api, ChoreColumn.done, ['Dishes']);
    await pumpNativeApp(tester, api: api);

    await tester.dragFrom(
      tester.getCenter(find.text('Bins')),
      tester.getCenter(find.text('Dishes')) -
          tester.getCenter(find.text('Bins')),
    );
    await tester.pumpAndSettle();

    expect(await titlesIn(api, ChoreColumn.todo), ['Bins']);
    expect(find.text('Edit Chore'), findsNothing);
  });

  testWidgets('tapping a Chore still opens the editor', (tester) async {
    final api = FakeChorebanApi();
    await seed(api, ChoreColumn.todo, ['Bins']);
    await pumpNativeApp(tester, api: api);

    await tester.tap(find.text('Bins'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Chore'), findsOneWidget);
  });

  testWidgets('a drop the server rejects shows the error and reloads', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await seed(api, ChoreColumn.todo, ['Bins', 'Dishes']);
    await pumpNativeApp(tester, api: api);
    final board = await api.getBoard();
    final dishes = board.columns.first.chores.last;
    await api.deleteChore(dishes.id); // say, from another Member's phone

    await dragChore(tester, 'Dishes', tester.getCenter(find.text('Bins')));

    expect(find.text("There's no such Chore."), findsOneWidget);
    expect(find.text('Dishes'), findsNothing);
  });
}
