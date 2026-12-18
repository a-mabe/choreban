import 'dart:convert';

import 'package:http/http.dart' as http;

import 'choreban_api.dart';

/// [ChorebanApi] over HTTP, for a server at [address].
class HttpChorebanApi implements ChorebanApi {
  HttpChorebanApi(this.address, {http.Client? client})
    : _client = client ?? http.Client();

  /// The server's address, e.g. `http://choreban.home:8080`.
  final Uri address;
  final http.Client _client;

  static const _timeout = Duration(seconds: 10);

  @override
  Future<void> checkHealth() async {
    final body = await _get('/api/health');
    if (body is! Map || body['status'] != 'ok') {
      throw HouseholdUnreachable('unexpected health response: $body');
    }
  }

  @override
  Future<Board> getBoard() async =>
      Board.fromJson(await _get('/api/board') as Map<String, dynamic>);

  /// GETs [path] and decodes its JSON body. Any failure to get a successful
  /// JSON answer means the Household can't be reached.
  Future<Object?> _get(String path) async {
    try {
      final res = await _client.get(address.resolve(path)).timeout(_timeout);
      if (res.statusCode != 200) {
        throw HouseholdUnreachable('GET $path: status ${res.statusCode}');
      }
      return jsonDecode(utf8.decode(res.bodyBytes));
    } on HouseholdUnreachable {
      rethrow;
    } catch (e) {
      throw HouseholdUnreachable(e);
    }
  }
}
