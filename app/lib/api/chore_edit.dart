/// The changes a Member made to a Chore in the editor, sent as a partial
/// update (`PATCH /api/chores/{id}`): only the fields set here are sent, so
/// saving one field never overwrites another Member's change to a different
/// field.
///
/// Fields are null when unchanged. To add an editable field, add it here and
/// to [toJson]. A field that can be cleared (Due date, Assignee) needs a way
/// to say "clear it" that differs from "unchanged"; notes uses the empty
/// string for that.
class ChoreEdit {
  const ChoreEdit({this.title, this.notes});

  /// The new title, or null to leave it as it is.
  final String? title;

  /// The new notes, '' to clear them, or null to leave them as they are.
  final String? notes;

  /// Whether nothing changed.
  bool get isEmpty => title == null && notes == null;

  Map<String, Object?> toJson() => {
    if (title != null) 'title': title,
    if (notes != null) 'notes': notes!.isEmpty ? null : notes,
  };
}
