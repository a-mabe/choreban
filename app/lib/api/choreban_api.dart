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
}

/// The server can't be reached, or what answered isn't a Choreban server.
class HouseholdUnreachable implements Exception {
  const HouseholdUnreachable(this.cause);

  final Object cause;

  @override
  String toString() => 'HouseholdUnreachable: $cause';
}
