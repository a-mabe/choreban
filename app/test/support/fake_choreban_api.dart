import 'package:choreban/api/choreban_api.dart';

/// An in-memory [ChorebanApi] for widget tests.
///
/// It holds the Household's data in memory and can be switched to
/// [reachable] = false to act like a server that can't be reached.
class FakeChorebanApi implements ChorebanApi {
  FakeChorebanApi({this.reachable = true, DateTime? today})
    : today = today ?? DateTime.now();

  /// The day it is in the Household timezone, which decides Overdue as the
  /// server does.
  DateTime today;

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
      for (final c in ChoreColumn.values)
        BoardColumn(c, [for (final chore in _chores[c]!) _withOverdue(chore)]),
    ]);
  }

  final List<Member> _members = [];

  @override
  Future<List<Member>> getMembers() async {
    _ensureReachable();
    return List.of(_members);
  }

  @override
  Future<Member> addMember(String name) async {
    _ensureReachable();
    final member = Member(id: _nextMemberId++, name: _validName(name));
    _members.add(member);
    return member;
  }

  @override
  Future<Member> renameMember(int id, String name) async {
    _ensureReachable();
    final i = _members.indexWhere((m) => m.id == id);
    if (i < 0) throw const ChorebanApiException(404, 'no such Member');
    return _members[i] = Member(id: id, name: _validName(name));
  }

  int _nextMemberId = 1;

  /// Trims [name] and rejects it if empty, as the server does.
  String _validName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ChorebanApiException(400, "Name can't be empty.");
    }
    return trimmed;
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
  /// the server does. An unknown id fails like the server's 404, and a
  /// History Chore like its 409.
  @override
  Future<Chore> moveChore(
    int id, {
    required ChoreColumn to,
    int? position,
  }) async {
    _ensureReachable();
    if (_history.any((c) => c.id == id)) {
      throw const ChorebanApiException(
        409,
        'That Chore is in the History. Restore it to put it back on the Board.',
      );
    }
    final old = _find(id);
    if (old == null) {
      throw const ChorebanApiException(404, "There's no such Chore.");
    }
    final others = _chores[to]!.where((c) => c.id != id).length;
    if (position != null && (position < 0 || position > others)) {
      throw const ChorebanApiException(
        400,
        'That position is outside the column.',
      );
    }
    _chores[old.column]!.remove(old);
    final moved = Chore(
      id: old.id,
      title: old.title,
      notes: old.notes,
      column: to,
      createdAt: old.createdAt,
      dueDate: old.dueDate,
      movedIntoDoneAt: to != ChoreColumn.done
          ? null
          : old.column == ChoreColumn.done
          ? old.movedIntoDoneAt
          : DateTime.now().toUtc(),
    );
    _chores[to]!.insert(position ?? 0, moved);
    return _withOverdue(moved);
  }

  Chore? _find(int id) {
    for (final chores in _chores.values) {
      for (final c in chores) {
        if (c.id == id) return c;
      }
    }
    return null;
  }

  /// Changes only the fields [edit] sets, with the server's validation.
  @override
  Future<Chore> editChore(int id, ChoreEdit edit) async {
    _ensureReachable();
    final title = edit.title?.trim();
    if (title != null && title.isEmpty) {
      throw const ChorebanApiException(400, 'A Chore needs a title.');
    }
    for (final chores in _chores.values) {
      final i = chores.indexWhere((c) => c.id == id);
      if (i < 0) continue;
      final old = chores[i];
      return _withOverdue(
        chores[i] = Chore(
          id: old.id,
          title: title ?? old.title,
          notes: edit.notes ?? old.notes,
          column: old.column,
          createdAt: old.createdAt,
          movedIntoDoneAt: old.movedIntoDoneAt,
          dueDate: edit.clearDueDate ? null : _day(edit.dueDate) ?? old.dueDate,
        ),
      );
    }
    throw const ChorebanApiException(404, "There's no such Chore.");
  }

  /// Deletes a Chore from whichever column or the History holds it, with
  /// the server's 404 if there is none.
  @override
  Future<void> deleteChore(int id) async {
    _ensureReachable();
    for (final chores in [..._chores.values, _history]) {
      final before = chores.length;
      chores.removeWhere((c) => c.id == id);
      if (chores.length < before) return;
    }
    throw const ChorebanApiException(404, "There's no such Chore.");
  }

  /// History Chores, in no particular order; [getHistory] sorts them.
  final List<Chore> _history = [];

  /// Stands in for 7 days passing: takes the Chore [id] out of Done and
  /// puts it in the History, as the server would.
  void moveToHistory(int id) {
    final chore = _find(id);
    if (chore == null || chore.column != ChoreColumn.done) {
      throw StateError('Chore $id is not in Done');
    }
    _chores[ChoreColumn.done]!.remove(chore);
    _history.add(chore);
  }

  @override
  Future<List<Chore>> getHistory() async {
    _ensureReachable();
    return [for (final c in _history) _withOverdue(c)]
      ..sort((a, b) => b.movedIntoDoneAt!.compareTo(a.movedIntoDoneAt!));
  }

  /// Puts a History Chore back at the top of To do, with the server's 404
  /// and 409.
  @override
  Future<Chore> restoreChore(int id) async {
    _ensureReachable();
    final i = _history.indexWhere((c) => c.id == id);
    if (i < 0) {
      if (_find(id) == null) {
        throw const ChorebanApiException(404, "There's no such Chore.");
      }
      throw const ChorebanApiException(
        409,
        "That Chore isn't in the History, so there's nothing to restore.",
      );
    }
    final old = _history.removeAt(i);
    final restored = Chore(
      id: old.id,
      title: old.title,
      notes: old.notes,
      column: ChoreColumn.todo,
      createdAt: old.createdAt,
      dueDate: old.dueDate,
    );
    _chores[ChoreColumn.todo]!.insert(0, restored);
    return _withOverdue(restored);
  }

  static DateTime? _day(DateTime? t) =>
      t == null ? null : DateTime(t.year, t.month, t.day);

  /// [chore] with Overdue worked out as the server does: in To do or Doing
  /// with a Due date before [today].
  Chore _withOverdue(Chore chore) => Chore(
    id: chore.id,
    title: chore.title,
    notes: chore.notes,
    column: chore.column,
    createdAt: chore.createdAt,
    movedIntoDoneAt: chore.movedIntoDoneAt,
    dueDate: chore.dueDate,
    overdue:
        chore.column != ChoreColumn.done &&
        chore.dueDate != null &&
        chore.dueDate!.isBefore(_day(today)!),
  );

  void _ensureReachable() {
    if (!reachable) throw const HouseholdUnreachable('fake is unreachable');
  }
}
