import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'api/http_choreban_api.dart';
import 'app.dart';
import 'connection/address_store.dart';
import 'connection/web_server_address.dart';

/// Development only: the Choreban server the web app talks to when run with
/// `flutter run -d chrome --dart-define=CHOREBAN_SERVER=http://localhost:8080`.
const _serverOverride = String.fromEnvironment('CHOREBAN_SERVER');

void main() {
  runApp(
    ChorebanApp(
      connect: (address) => HttpChorebanApi(address),
      addressStore: SharedPreferencesAddressStore(),
      // The web build is served by the Household's server, so it talks to
      // the address it came from (unless overridden during development).
      webOrigin: kIsWeb
          ? webServerAddress(override: _serverOverride, pageUrl: Uri.base)
          : null,
    ),
  );
}
