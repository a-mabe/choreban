import 'package:choreban/api/choreban_api.dart';

/// An in-memory [ChorebanApi] for widget tests.
///
/// It holds the Household's data in memory and can be switched to
/// [reachable] = false to act like a server that can't be reached.
class FakeChorebanApi implements ChorebanApi {
  FakeChorebanApi({this.reachable = true});

  /// Whether calls succeed. When false, every call throws
  /// [HouseholdUnreachable].
  bool reachable;

  /// How many times the Board has been loaded.
  int boardLoads = 0;

  final Map<ChoreColumn, List<Chore>> _chores = {
    for (final c in ChoreColumn.values) c: [],
  };

  @override
  Future<void> checkHealth() async => _ensureReachable();

  @override
  Future<Board> getBoard() async {
    _ensureReachable();
    boardLoads++;
    return Board([
      for (final c in ChoreColumn.values) BoardColumn(c, List.of(_chores[c]!)),
    ]);
  }

  int _nextId = 1;

  /// Adds a Chore at the top of To do, rejecting a blank title with the
  /// same error the server gives.
  @override
  Future<Chore> createChore({required String title, String notes = ''}) async {
    _ensureReachable();
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw const ChorebanApiException(400, 'A Chore needs a title.');
    }
    final chore = Chore(
      id: _nextId++,
      title: trimmed,
      notes: notes,
      column: ChoreColumn.todo,
      createdAt: DateTime.now().toUtc(),
    );
    _chores[ChoreColumn.todo]!.insert(0, chore);
    return chore;
  }

  /// Deletes a Chore from whichever column holds it, with the server's 404
  /// if there is none.
  @override
  Future<void> deleteChore(int id) async {
    _ensureReachable();
    for (final chores in _chores.values) {
      final before = chores.length;
      chores.removeWhere((c) => c.id == id);
      if (chores.length < before) return;
    }
    throw const ChorebanApiException(404, "There's no such Chore.");
  }

  void _ensureReachable() {
    if (!reachable) throw const HouseholdUnreachable('fake is unreachable');
  }
}
