import 'field_update.dart';
import 'models.dart';

export 'field_update.dart';

/// The changes a Member made to a Chore in the editor, sent as a partial
/// update (`PATCH /api/chores/{id}`): only the fields set here are sent, so
/// saving one field never overwrites another Member's change to a different
/// field.
///
/// Fields are null when unchanged. To add an editable field, add it here and
/// to [toJson]. A field that can be cleared (Due date, Assignee) is a
/// [FieldUpdate], so "clear it" differs from "unchanged"; notes uses the
/// empty string for that.
class ChoreEdit {
  const ChoreEdit({this.title, this.notes, this.dueDate, this.assignee});

  /// The new title, or null to leave it as it is.
  final String? title;

  /// The new notes, '' to clear them, or null to leave them as they are.
  final String? notes;

  /// The new Due date (a day; any time of day is ignored),
  /// [FieldUpdate.clear] to clear it, or null to leave it as it is.
  final FieldUpdate<DateTime>? dueDate;

  /// The Member id to assign, [FieldUpdate.clear] for no Assignee, or null
  /// to leave the Assignee as it is.
  final FieldUpdate<int>? assignee;

  /// Whether nothing changed.
  bool get isEmpty =>
      title == null && notes == null && dueDate == null && assignee == null;

  Map<String, Object?> toJson() => {
    if (title != null) 'title': title,
    if (notes != null) 'notes': notes!.isEmpty ? null : notes,
    if (dueDate != null)
      'dueDate': switch (dueDate!.value) {
        final DateTime day => formatDueDate(day),
        null => null,
      },
    if (assignee != null) 'assigneeId': assignee!.value,
  };
}
