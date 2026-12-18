/// The server address the web app uses.
///
/// Normally the web build is served by the Household's server, so it talks
/// to the address the page came from ([pageUrl]). During development,
/// `flutter run -d chrome` serves the page from Flutter's own development
/// server instead; pass the Choreban server's address as [override] (from
/// `--dart-define=CHOREBAN_SERVER=...`) to talk to it. The server must then be
/// started with `-dev-cors` naming the page's origin.
Uri webServerAddress({required String override, required Uri pageUrl}) {
  if (override.isNotEmpty) return Uri.parse(override);
  return Uri.parse(pageUrl.origin);
}
