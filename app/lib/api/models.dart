/// API models, written by hand to mirror the Go server's JSON (ADR 0004).
/// The shared fixtures in `fixtures/` check that both sides agree.
library;

/// One of the Board's three fixed columns.
enum ChoreColumn {
  todo('To do'),
  doing('Doing'),
  done('Done');

  const ChoreColumn(this.label);

  /// The column's name as shown to Members.
  final String label;

  static ChoreColumn fromJson(Object? json) => ChoreColumn.values.firstWhere(
    (c) => c.name == json,
    orElse: () => throw FormatException('unknown column: $json'),
  );
}

/// The Household's Board: its columns in the server's order.
class Board {
  const Board(this.columns);

  factory Board.fromJson(Map<String, dynamic> json) => Board([
    for (final c in json['columns'] as List)
      BoardColumn.fromJson(c as Map<String, dynamic>),
  ]);

  final List<BoardColumn> columns;
}

/// One column of the Board and its Chores, in their shared order.
class BoardColumn {
  const BoardColumn(this.column, this.chores);

  factory BoardColumn.fromJson(Map<String, dynamic> json) =>
      BoardColumn(ChoreColumn.fromJson(json['column']), [
        for (final c in json['chores'] as List)
          Chore.fromJson(c as Map<String, dynamic>),
      ]);

  final ChoreColumn column;
  final List<Chore> chores;
}

/// A Chore, as the server describes it.
class Chore {
  const Chore({
    required this.id,
    required this.title,
    this.notes = '',
    required this.column,
    required this.createdAt,
    this.movedIntoDoneAt,
    this.dueDate,
    this.overdue = false,
    this.assignee,
  });

  factory Chore.fromJson(Map<String, dynamic> json) => Chore(
    id: json['id'] as int,
    title: json['title'] as String,
    notes: json['notes'] as String,
    column: ChoreColumn.fromJson(json['column']),
    createdAt: DateTime.parse(json['createdAt'] as String),
    movedIntoDoneAt: switch (json['movedIntoDoneAt']) {
      final String at => DateTime.parse(at),
      _ => null,
    },
    dueDate: switch (json['dueDate']) {
      final String day => parseDueDate(day),
      _ => null,
    },
    overdue: json['overdue'] as bool,
    assignee: switch (json['assignee']) {
      final Map<String, dynamic> m => Member.fromJson(m),
      _ => null,
    },
  );

  final int id;
  final String title;

  /// Empty when the Chore has no notes.
  final String notes;
  final ChoreColumn column;
  final DateTime createdAt;

  /// When the Chore last moved into Done; null while it is outside Done.
  final DateTime? movedIntoDoneAt;

  /// The day the Chore should be finished by (a day only: midnight, local
  /// time), or null if it has none.
  final DateTime? dueDate;

  /// Whether the Chore is Overdue, as the server worked it out in the
  /// Household timezone. Never true in Done.
  final bool overdue;

  /// The Member the Chore is assigned to, with their current name, or null.
  final Member? assignee;
}

/// Reads a Due date as the API writes it, `YYYY-MM-DD`.
DateTime parseDueDate(String day) {
  final [y, m, d] = day.split('-').map(int.parse).toList();
  return DateTime(y, m, d);
}

/// Writes a Due date the way the API takes it, `YYYY-MM-DD`.
String formatDueDate(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// A person who belongs to the Household. All Members are equals.
class Member {
  const Member({required this.id, required this.name});

  factory Member.fromJson(Map<String, dynamic> json) =>
      Member(id: json['id'] as int, name: json['name'] as String);

  final int id;
  final String name;
}
