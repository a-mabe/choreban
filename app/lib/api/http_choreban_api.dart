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
      // Something answered with an error: not a working Choreban server.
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
  Future<List<Member>> getMembers() async {
    final body = await _send('GET', '/api/members') as Map<String, dynamic>;
    return [
      for (final m in body['members'] as List)
        Member.fromJson(m as Map<String, dynamic>),
    ];
  }

  @override
  Future<Member> addMember(String name) async => Member.fromJson(
    await _send('POST', '/api/members', body: {'name': name})
        as Map<String, dynamic>,
  );

  @override
  Future<Member> renameMember(int id, String name) async => Member.fromJson(
    await _send('PATCH', '/api/members/$id', body: {'name': name})
        as Map<String, dynamic>,
  );

  @override
  Future<void> removeMember(int id) => _send('DELETE', '/api/members/$id');

  @override
  Future<Chore> createChore({
    required String title,
    String notes = '',
    DateTime? dueDate,
    int? assigneeId,
  }) async => Chore.fromJson(
    await _send(
      'POST',
      '/api/chores',
      body: {
        'title': title,
        'notes': notes,
        if (dueDate != null) 'dueDate': formatDueDate(dueDate),
        'assigneeId': ?assigneeId,
      },
    ) as Map<String, dynamic>,
  );

  @override
  Future<Chore> moveChore(
    int id, {
    required ChoreColumn to,
    int? position,
  }) async => Chore.fromJson(
    await _send(
      'POST',
      '/api/chores/$id/move',
      body: {'column': to.name, 'position': ?position},
    ) as Map<String, dynamic>,
  );

  @override
  Future<Chore> editChore(int id, ChoreEdit edit) async => Chore.fromJson(
    await _send('PATCH', '/api/chores/$id', body: edit.toJson())
        as Map<String, dynamic>,
  );

  @override
  Future<void> deleteChore(int id) => _send('DELETE', '/api/chores/$id');

  @override
  Future<List<Chore>> getHistory() async {
    final body = await _send('GET', '/api/history') as Map<String, dynamic>;
    return [
      for (final c in body['chores'] as List)
        Chore.fromJson(c as Map<String, dynamic>),
    ];
  }

  @override
  Future<Chore> restoreChore(int id) async => Chore.fromJson(
    await _send('POST', '/api/history/$id/restore') as Map<String, dynamic>,
  );

  /// Sends a request to [path], with [body] as JSON if given, and decodes the
  /// JSON answer.
  ///
  /// A non-2xx answer carrying the API's `{"error": ...}` body throws
  /// [ChorebanApiException]. Any other failure to get a JSON answer (no
  /// connection, a timeout, something other than a Choreban server
  /// answering) throws [HouseholdUnreachable].
  Future<Object?> _send(String method, String path, {Object? body}) async {
    final http.Response res;
    try {
      final request = http.Request(method, address.resolve(path));
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      res = await http.Response.fromStream(
        await _client.send(request).timeout(_timeout),
      ).timeout(_timeout);
    } catch (e) {
      throw HouseholdUnreachable(e);
    }
    if (res.statusCode == 204) return null;
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (e) {
      throw HouseholdUnreachable('$method $path: status ${res.statusCode}, $e');
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return json;
    if (json is Map && json['error'] is String) {
      throw ChorebanApiException(res.statusCode, json['error'] as String);
    }
    throw HouseholdUnreachable('$method $path: status ${res.statusCode}');
  }
}
