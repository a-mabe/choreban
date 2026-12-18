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

  /// Moves a Chore to the top of [to], keeping moved-into-Done-at the way
  /// the server does. An unknown id fails like the server's 404.
  @override
  Future<Chore> moveChore(int id, {required ChoreColumn to}) async {
    _ensureReachable();
    final old = _find(id);
    if (old == null) {
      throw const ChorebanApiException(404, 'There is no such Chore.');
    }
    _chores[old.column]!.remove(old);
    final moved = Chore(
      id: old.id,
      title: old.title,
      notes: old.notes,
      column: to,
      createdAt: old.createdAt,
      movedIntoDoneAt: to != ChoreColumn.done
          ? null
          : old.column == ChoreColumn.done
          ? old.movedIntoDoneAt
          : DateTime.now().toUtc(),
    );
    _chores[to]!.insert(0, moved);
    return moved;
  }

  /// Removes a Chore without the app knowing, as if another Member's device
  /// had deleted it.
  Future<void> deleteChoreForTest(int id) async {
    for (final chores in _chores.values) {
      chores.removeWhere((c) => c.id == id);
    }
  }

  Chore? _find(int id) {
    for (final chores in _chores.values) {
      for (final c in chores) {
        if (c.id == id) return c;
      }
    }
    return null;
  }

  void _ensureReachable() {
    if (!reachable) throw const HouseholdUnreachable('fake is unreachable');
  }
}
