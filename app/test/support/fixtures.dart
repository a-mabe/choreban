import 'dart:io';

/// Reads a shared JSON fixture from the repo's `fixtures/` directory.
///
/// The same files are checked against real server responses by the Go tests,
/// so parsing them here keeps the Dart models in step with the server.
String readFixture(String name) => File('../fixtures/$name').readAsStringSync();
