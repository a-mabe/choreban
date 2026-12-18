import 'package:choreban/api/choreban_api.dart';
import 'package:choreban/app.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_choreban_api.dart';
import 'in_memory_address_store.dart';

/// The address the fake Household's server answers at.
final householdAddress = Uri.parse('http://choreban.home:8080');

/// Starts the app on a native platform, with [api] answering at
/// [householdAddress], [otherServers] at their addresses, and nothing
/// answering anywhere else.
///
/// [store] holds the saved server address; by default one is already saved,
/// so the app opens straight to the Board.
Future<void> pumpNativeApp(
  WidgetTester tester, {
  required FakeChorebanApi api,
  InMemoryAddressStore? store,
  Map<Uri, FakeChorebanApi> otherServers = const {},
}) async {
  final servers = {householdAddress: api, ...otherServers};
  await tester.pumpWidget(
    ChorebanApp(
      connect: (address) =>
          servers[address] ?? FakeChorebanApi(reachable: false),
      addressStore: store ?? InMemoryAddressStore(householdAddress),
    ),
  );
  await tester.pumpAndSettle();
}

/// Starts the app as the web build served from [origin].
Future<void> pumpWebApp(
  WidgetTester tester, {
  required Uri origin,
  required ChorebanApi Function(Uri address) connect,
}) async {
  await tester.pumpWidget(
    ChorebanApp(
      connect: connect,
      addressStore: InMemoryAddressStore(),
      webOrigin: origin,
    ),
  );
  await tester.pumpAndSettle();
}
