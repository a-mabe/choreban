import 'package:choreban/api/choreban_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_choreban_api.dart';

void main() {
  testWidgets('shows the three columns in the server order', (tester) async {
    await pumpNativeApp(tester, api: FakeChorebanApi());

    final headers = ['To do', 'Doing', 'Done'];
    for (final h in headers) {
      expect(find.text(h), findsOneWidget);
    }
    final xs = [for (final h in headers) tester.getTopLeft(find.text(h)).dx];
    expect(xs, orderedEquals([...xs]..sort()));
  });
  testWidgets('an unreachable server shows a message, and retry reloads', (
    tester,
  ) async {
    final api = FakeChorebanApi(reachable: false);
    await pumpNativeApp(tester, api: api);

    expect(find.text("Can't reach the Household"), findsOneWidget);
    expect(find.text('To do'), findsNothing);

    api.reachable = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text("Can't reach the Household"), findsNothing);
    expect(find.text('To do'), findsOneWidget);
  });
  testWidgets('an error loading the Board shows the server\'s message, and '
      'retry reloads', (tester) async {
    final api = FakeChorebanApi();
    await api.createChore(title: 'Take out the bins');
    api.loadError = const ChorebanApiException(500, 'could not load the Board');
    await pumpNativeApp(tester, api: api);

    expect(find.text('could not load the Board'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    api.loadError = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('could not load the Board'), findsNothing);
    expect(find.text('Take out the bins'), findsOneWidget);
  });
  testWidgets('loads the Board when the app opens', (tester) async {
    final api = FakeChorebanApi();
    await pumpNativeApp(tester, api: api);

    expect(api.boardLoads, 1);
  });

  testWidgets('refreshes when the app comes to the front', (tester) async {
    final api = FakeChorebanApi();
    await pumpNativeApp(tester, api: api);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(api.boardLoads, 2);
  });

  testWidgets('refreshes on pull-to-refresh', (tester) async {
    final api = FakeChorebanApi();
    await pumpNativeApp(tester, api: api);

    await tester.fling(find.text('Doing'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(api.boardLoads, 2);
  });
}
