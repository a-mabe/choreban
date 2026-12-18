import 'chore_edit.dart';
import 'models.dart';

export 'chore_edit.dart';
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

  /// Removes Member [id], who becomes a Former Member: their To do and Doing
  /// Chores become unassigned, and Chores in Done and the History keep them
  /// as Assignee. An unknown or Former Member throws [ChorebanApiException].
  Future<void> removeMember(int id);

  /// Adds a Chore at the top of To do and returns it. Throws
  /// [ChorebanApiException] if the server rejects it (for example, an empty
  /// title, or an [assigneeId] that isn't a Member). [dueDate] is a day;
  /// any time of day is ignored.
  Future<Chore> createChore({
    required String title,
    String notes = '',
    DateTime? dueDate,
    int? assigneeId,
  });

  /// Moves a Chore into column [to] and returns it. It goes to the top, or
  /// with [position] to that zero-based index in the column, counted without
  /// the moved Chore. Throws [ChorebanApiException] if the server rejects the
  /// move (for example, the Chore no longer exists, or [position] is past the
  /// end of the column).
  Future<Chore> moveChore(int id, {required ChoreColumn to, int? position});

  /// Saves [edit] to the Chore with [id], changing only the fields it sets,
  /// and returns the updated Chore. Throws [ChorebanApiException] if the
  /// server rejects it (for example, an empty title, or a Chore that no
  /// longer exists).
  Future<Chore> editChore(int id, ChoreEdit edit);

  /// Deletes a Chore permanently; it does not go to the History. Throws
  /// [ChorebanApiException] (404) if there is no such Chore.
  Future<void> deleteChore(int id);

  /// Loads the History: Chores that have been in Done for 7 days, newest
  /// moved-into-Done-at first.
  Future<List<Chore>> getHistory();

  /// Puts a History Chore back at the top of To do and returns it. Throws
  /// [ChorebanApiException]: 404 if there is no such Chore, 409 if it isn't
  /// in the History.
  Future<Chore> restoreChore(int id);
}

/// The server answered with an error, such as a validation failure.
/// [message] is the server's explanation, fit to show to Members.
class ChorebanApiException implements Exception {
  const ChorebanApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => 'ChorebanApiException($statusCode): $message';
}

/// The server can't be reached, or what answered isn't a Choreban server.
class HouseholdUnreachable implements Exception {
  const HouseholdUnreachable(this.cause);

  final Object cause;

  @override
  String toString() => 'HouseholdUnreachable: $cause';
}
