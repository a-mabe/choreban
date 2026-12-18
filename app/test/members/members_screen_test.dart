import 'package:choreban/api/choreban_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_choreban_api.dart';

void main() {
  Future<void> openMembers(WidgetTester tester, FakeChorebanApi api) async {
    await pumpNativeApp(tester, api: api);
    await tester.tap(find.byTooltip('Members'));
    await tester.pumpAndSettle();
  }

  testWidgets('lists the current Members from the Board', (tester) async {
    final api = FakeChorebanApi();
    await api.addMember('Sam');
    await api.addMember('Alex');

    await openMembers(tester, api);

    expect(find.text('Sam'), findsOneWidget);
    expect(find.text('Alex'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Sam')).dy,
      lessThan(tester.getTopLeft(find.text('Alex')).dy),
    );
  });

  testWidgets('adds a Member', (tester) async {
    final api = FakeChorebanApi();
    await openMembers(tester, api);

    await tester.tap(find.byTooltip('Add Member'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Sam');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(find.text('Sam'), findsOneWidget);
    expect((await api.getMembers()).map((m) => m.name), ['Sam']);
  });

  testWidgets('adding a Member with an empty name shows the error', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await openMembers(tester, api);

    await tester.tap(find.byTooltip('Add Member'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(find.text("Name can't be empty."), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(await api.getMembers(), isEmpty);
  });

  testWidgets('renames a Member', (tester) async {
    final api = FakeChorebanApi();
    await api.addMember('Sam');
    await openMembers(tester, api);

    await tester.tap(find.text('Sam'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Sam'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Samantha');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Samantha'), findsOneWidget);
    expect(find.text('Sam'), findsNothing);
    expect((await api.getMembers()).map((m) => m.name), ['Samantha']);
  });

  testWidgets('renaming a Member to an empty name shows the error', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await api.addMember('Sam');
    await openMembers(tester, api);

    await tester.tap(find.text('Sam'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text("Name can't be empty."), findsOneWidget);
    expect((await api.getMembers()).map((m) => m.name), ['Sam']);
  });

  testWidgets('an unreachable server shows a message, and retry reloads', (
    tester,
  ) async {
    final api = FakeChorebanApi();
    await api.addMember('Sam');
    await pumpNativeApp(tester, api: api);
    api.reachable = false;
    await tester.tap(find.byTooltip('Members'));
    await tester.pumpAndSettle();

    expect(find.text("Can't reach the Household"), findsOneWidget);

    api.reachable = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text("Can't reach the Household"), findsNothing);
    expect(find.text('Sam'), findsOneWidget);
  });

  testWidgets('an error loading the Members shows the server\'s message, '
      'and retry reloads', (tester) async {
    final api = FakeChorebanApi();
    await api.addMember('Sam');
    await pumpNativeApp(tester, api: api);
    api.loadError = const ChorebanApiException(500, 'could not read Members');
    await tester.tap(find.byTooltip('Members'));
    await tester.pumpAndSettle();

    expect(find.text('could not read Members'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    api.loadError = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('could not read Members'), findsNothing);
    expect(find.text('Sam'), findsOneWidget);
  });
}
