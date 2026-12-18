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
          assignee: renamed,
        );
      }
    }
    return renamed;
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

  /// The Member [id] as an Assignee, or the server's 400 if there's no such
  /// Member.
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
      assignee: assigneeId == null ? null : _assignable(assigneeId),
    );
    _chores[ChoreColumn.todo]!.insert(0, chore);
    return chore;
  }

  /// Moves a Chore to the top of [to], keeping moved-into-Done-at the way
  /// the server does. An unknown id fails like the server's 404.
  @override
  Future<Chore> moveChore(
    int id, {
    required ChoreColumn to,
    int? position,
  }) async {
    _ensureReachable();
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
      movedIntoDoneAt: to != ChoreColumn.done
          ? null
          : old.column == ChoreColumn.done
          ? old.movedIntoDoneAt
          : DateTime.now().toUtc(),
      assignee: old.assignee,
    );
    _chores[to]!.insert(position ?? 0, moved);
    return moved;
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
      return chores[i] = Chore(
        id: old.id,
        title: title ?? old.title,
        notes: edit.notes ?? old.notes,
        column: old.column,
        createdAt: old.createdAt,
        movedIntoDoneAt: old.movedIntoDoneAt,
        assignee: edit.assignee == null ? old.assignee : assignee,
      );
    }
    throw const ChorebanApiException(404, "There's no such Chore.");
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
    return List.of(_history)
      ..sort((a, b) => b.movedIntoDoneAt!.compareTo(a.movedIntoDoneAt!));
  }

  void _ensureReachable() {
    if (!reachable) throw const HouseholdUnreachable('fake is unreachable');
  }
}
