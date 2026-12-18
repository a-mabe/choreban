/// A change to a field that can be cleared, for partial updates where "not
/// sent" (unchanged) must differ from "clear it".
///
/// Hold it in a nullable field: null means unchanged, [FieldUpdate.set] gives
/// a new value, and [FieldUpdate.clear] removes the value (sent as JSON null).
/// Used by [ChoreEdit] for the Assignee, and meant for the Due date too.
class FieldUpdate<T extends Object> {
  /// Set the field to [value].
  const FieldUpdate.set(T this.value);

  /// Clear the field.
  const FieldUpdate.clear() : value = null;

  /// The new value, or null when clearing.
  final T? value;

  @override
  bool operator ==(Object other) =>
      other is FieldUpdate<T> && other.value == value;

  @override
  int get hashCode => value.hashCode;
}
