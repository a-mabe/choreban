import 'package:choreban/connection/web_server_address.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the web app talks to the address it was served from', () {
    final address = webServerAddress(
      override: '',
      pageUrl: Uri.parse('http://choreban.home:8080/#/board'),
    );

    expect(address, Uri.parse('http://choreban.home:8080'));
  });

  test('a CHOREBAN_SERVER override wins, for flutter run during development',
      () {
    final address = webServerAddress(
      override: 'http://localhost:8080',
      pageUrl: Uri.parse('http://localhost:5050/'),
    );

    expect(address, Uri.parse('http://localhost:8080'));
  });
}
