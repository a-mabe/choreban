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

  /// When set, loading the Board, the History or the Members throws it, as
  /// a server answering with a JSON error would.
  ChorebanApiException? loadError;

  /// How many times the Board has been loaded.
  int boardLoads = 0;

  final Map<ChoreColumn, List<Chore>> _chores = {
    for (final c in ChoreColumn.values) c: [],
  };

  @override
  Future<void> checkHealth() async => _ensureReachable();

  @override
  Future<Board> getBoard() async {
    _ensureLoadable();
    boardLoads++;
    return Board([
      for (final c in ChoreColumn.values)
        BoardColumn(c, [for (final chore in _chores[c]!) _withOverdue(chore)]),
    ]);
  }

  final List<Member> _members = [];

  @override
  Future<List<Member>> getMembers() async {
    _ensureLoadable();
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
    if (i < 0) throw const ChorebanApiException(404, "There's no such Member.");
    final renamed = _members[i] = Member(id: id, name: _validName(name));
    // Chores show their Assignee's current name, as the server does.
    for (final chores in _chores.values) {
      for (var j = 0; j < chores.length; j++) {
        final c = chores[j];
        if (c.assignee?.id != id) continue;
        chores[j] = Chore(
          id: c.id,
          title: c.title,
          notes: c.notes,
          column: c.column,
          createdAt: c.createdAt,
          movedIntoDoneAt: c.movedIntoDoneAt,
          dueDate: c.dueDate,
          assignee: renamed,
        );
      }
    }
    return renamed;
  }

  /// Makes Member [id] a Former Member, as the server does: they leave the
  /// list, and their To do and Doing Chores become unassigned.
  @override
  Future<void> removeMember(int id) async {
    _ensureReachable();
    final i = _members.indexWhere((m) => m.id == id);
    if (i < 0) throw const ChorebanApiException(404, "There's no such Member.");
    _formerMembers.add(_members.removeAt(i));
    for (final column in [ChoreColumn.todo, ChoreColumn.doing]) {
      final chores = _chores[column]!;
      for (var j = 0; j < chores.length; j++) {
        final c = chores[j];
        if (c.assignee?.id != id) continue;
        chores[j] = Chore(
          id: c.id,
          title: c.title,
          notes: c.notes,
          column: c.column,
          createdAt: c.createdAt,
          movedIntoDoneAt: c.movedIntoDoneAt,
          dueDate: c.dueDate,
        );
      }
    }
  }

  /// Former Members: no longer listed or assignable, but still named on
  /// their Done and History Chores.
  final List<Member> _formerMembers = [];

  bool _isFormer(Member? m) =>
      m != null && _formerMembers.any((f) => f.id == m.id);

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

  /// The Member [id] as an Assignee, or the server's 400 if there's no such
  /// current Member (a Former Member included).
  Member _assignable(int id) => _members.firstWhere(
    (m) => m.id == id,
    orElse: () => throw const ChorebanApiException(
      400,
      "There's no such Member to assign.",
    ),
  );

  /// Adds a Chore at the top of To do, rejecting a blank title with the
  /// same error the server gives.
  @override
  Future<Chore> createChore({
    required String title,
    String notes = '',
    DateTime? dueDate,
    int? assigneeId,
  }) async {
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
      dueDate: _day(dueDate),
      assignee: assigneeId == null ? null : _assignable(assigneeId),
    );
    _chores[ChoreColumn.todo]!.insert(0, chore);
    return _withOverdue(chore);
  }

  /// Moves a Chore to [position] in [to] (the top if null), keeping
  /// moved-into-Done-at the way the server does. An unknown id fails like
  /// the server's 404, and a History Chore like its 409. History Chores are
  /// not in [_chores], so [position] is a Board index, counted among the
  /// Chores on the Board as the server counts it.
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
      assignee: old.assignee,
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
    final assignee = switch (edit.assignee?.value) {
      final int id => _assignable(id),
      _ => null,
    };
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
          dueDate: switch (edit.dueDate) {
            null => old.dueDate,
            final update => _day(update.value),
          },
          assignee: edit.assignee == null ? old.assignee : assignee,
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
    _ensureLoadable();
    return [for (final c in _history) _withOverdue(c)]
      ..sort((a, b) => b.movedIntoDoneAt!.compareTo(a.movedIntoDoneAt!));
  }

  /// Puts a History Chore back at the top of To do, with the server's 404
  /// and 409. A Former Member Assignee is cleared.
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
      // A Former Member can't be an Assignee on the Board.
      assignee: _isFormer(old.assignee) ? null : old.assignee,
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
    assignee: chore.assignee,
    overdue:
        chore.column != ChoreColumn.done &&
        chore.dueDate != null &&
        chore.dueDate!.isBefore(_day(today)!),
  );

  void _ensureLoadable() {
    _ensureReachable();
    if (loadError case final error?) throw error;
  }

  void _ensureReachable() {
    if (!reachable) throw const HouseholdUnreachable('fake is unreachable');
  }
}
