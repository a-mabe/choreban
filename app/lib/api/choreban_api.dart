import 'models.dart';

export 'models.dart';

/// The one way screens talk to the Household's server.
///
/// [HttpChorebanApi] talks HTTP to a real server; widget tests use an
/// in-memory fake.
abstract interface class ChorebanApi {
  /// Completes if a Choreban server answers at this address, and throws
  /// [HouseholdUnreachable] otherwise.
  Future<void> checkHealth();

  /// Loads the Board: To do, Doing and Done, in that order.
  Future<Board> getBoard();

  /// Loads the Household's current Members, oldest first.
  Future<List<Member>> getMembers();

  /// Adds a Member. An empty name throws [ChorebanApiException].
  Future<Member> addMember(String name);

  /// Renames Member [id]. An empty name or an unknown id throws
  /// [ChorebanApiException].
  Future<Member> renameMember(int id, String name);
}

/// The server can't be reached, or what answered isn't a Choreban server.
class HouseholdUnreachable implements Exception {
  const HouseholdUnreachable(this.cause);

  final Object cause;

  @override
  String toString() => 'HouseholdUnreachable: $cause';
}

/// The server answered with an error, such as a validation failure (400) or
/// an unknown id (404). [message] is the server's message, fit to show to
/// the Member.
class ChorebanApiException implements Exception {
  const ChorebanApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => 'ChorebanApiException($statusCode): $message';
}
