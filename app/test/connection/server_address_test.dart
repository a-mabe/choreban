import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_choreban_api.dart';
import '../support/in_memory_address_store.dart';

void main() {
  Future<void> enterAddress(WidgetTester tester, String address) async {
    await tester.enterText(find.byType(TextField), address);
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
  }

  testWidgets('first launch asks for the server address', (tester) async {
    await pumpNativeApp(
      tester,
      api: FakeChorebanApi(),
      store: InMemoryAddressStore(),
    );

    expect(find.text('Server address'), findsOneWidget);
    expect(find.text('To do'), findsNothing);
  });

  testWidgets('an address that fails the health check is rejected', (
    tester,
  ) async {
    final store = InMemoryAddressStore();
    await pumpNativeApp(tester, api: FakeChorebanApi(), store: store);

    await enterAddress(tester, 'http://wrong.home:8080');

    expect(
      find.textContaining("Couldn't reach a Choreban server"),
      findsOneWidget,
    );
    expect(find.text('To do'), findsNothing);
    expect(store.address, isNull);
  });
  testWidgets('a working address is saved and the Board opens', (tester) async {
    final store = InMemoryAddressStore();
    await pumpNativeApp(tester, api: FakeChorebanApi(), store: store);

    await enterAddress(tester, ' choreban.home:8080 ');

    expect(store.address, householdAddress);
    expect(find.text('To do'), findsOneWidget);
  });

  testWidgets('a saved address is not asked for again', (tester) async {
    await pumpNativeApp(
      tester,
      api: FakeChorebanApi(),
      store: InMemoryAddressStore(householdAddress),
    );

    expect(find.text('Server address'), findsNothing);
    expect(find.text('To do'), findsOneWidget);
  });
  testWidgets('the address can be changed in settings', (tester) async {
    final store = InMemoryAddressStore(householdAddress);
    final moved = Uri.parse('http://new-server.home:8080');
    final movedApi = FakeChorebanApi();
    await pumpNativeApp(
      tester,
      api: FakeChorebanApi(),
      store: store,
      otherServers: {moved: movedApi},
    );

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('$householdAddress'), findsOneWidget);
    await enterAddress(tester, '$moved');

    expect(store.address, moved);
    expect(find.text('To do'), findsOneWidget);
    expect(movedApi.boardLoads, 1);
  });
  testWidgets('the web build uses its own address and never asks', (
    tester,
  ) async {
    final origin = Uri.parse('http://choreban.home:8080');
    final connected = <Uri>[];
    await pumpWebApp(
      tester,
      origin: origin,
      connect: (address) {
        connected.add(address);
        return FakeChorebanApi();
      },
    );

    expect(connected, [origin]);
    expect(find.text('Server address'), findsNothing);
    expect(find.byTooltip('Settings'), findsNothing);
    expect(find.text('To do'), findsOneWidget);
  });
}
