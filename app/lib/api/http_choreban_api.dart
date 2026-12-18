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
    final Object? body;
    try {
      body = await _send('GET', '/api/health');
    } on ChorebanApiException catch (e) {
      throw HouseholdUnreachable(e);
    }
    if (body is! Map || body['status'] != 'ok') {
      throw HouseholdUnreachable('unexpected health response: $body');
    }
  }

  @override
  Future<Board> getBoard() async =>
      Board.fromJson(await _send('GET', '/api/board') as Map<String, dynamic>);

  @override
  Future<Chore> createChore({required String title, String notes = ''}) async =>
      Chore.fromJson(
        await _send('POST', '/api/chores', {'title': title, 'notes': notes})
            as Map<String, dynamic>,
      );

  @override
  Future<Chore> moveChore(int id, {required ChoreColumn to}) async =>
      Chore.fromJson(
        await _send('POST', '/api/chores/$id/move', {'column': to.name})
            as Map<String, dynamic>,
      );

  /// Sends a request to [path], with [body] as JSON if given, and decodes the
  /// JSON answer.
  ///
  /// An error answer carrying the API's `{"error": ...}` shape throws
  /// [ChorebanApiException]. Anything else that isn't a successful JSON
  /// answer (no connection, a timeout, something other than a Choreban
  /// server) throws [HouseholdUnreachable].
  Future<Object?> _send(String method, String path, [Object? body]) async {
    final http.Response res;
    try {
      final request = http.Request(method, address.resolve(path));
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      res = await http.Response.fromStream(await _client.send(request))
          .timeout(_timeout);
    } catch (e) {
      throw HouseholdUnreachable(e);
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (e) {
      throw HouseholdUnreachable('$method $path: status ${res.statusCode}, $e');
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return decoded;
    if (decoded is Map && decoded['error'] is String) {
      throw ChorebanApiException(res.statusCode, decoded['error'] as String);
    }
    throw HouseholdUnreachable('$method $path: status ${res.statusCode}');
  }
}
