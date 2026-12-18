import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'api/http_choreban_api.dart';
import 'app.dart';
import 'connection/address_store.dart';

void main() {
  runApp(
    ChorebanApp(
      connect: (address) => HttpChorebanApi(address),
      addressStore: SharedPreferencesAddressStore(),
      // The web build is served by the Household's server, so it talks to
      // the address it came from.
      webOrigin: kIsWeb ? Uri.parse(Uri.base.origin) : null,
    ),
  );
}
