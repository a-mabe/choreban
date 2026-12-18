import 'package:flutter/material.dart';

import 'chore_details.dart';

/// The Due date row of the Chore forms: shows the chosen day (or "None"),
/// opens a date picker when tapped, and has a button to clear it.
class DueDateField extends StatelessWidget {
  const DueDateField({super.key, required this.value, required this.onChanged});

  /// The chosen Due date, or null for none.
  final DateTime? value;

  /// Called with the new day, or null when the Member clears it.
  final ValueChanged<DateTime?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: value ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Due date',
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.event),
      title: const Text('Due date'),
      subtitle: Text(switch (value) {
        final day? => formatDay(day),
        null => 'None',
      }),
      onTap: () => _pick(context),
      trailing: value == null
          ? null
          : IconButton(
              icon: const Icon(Icons.clear),
              tooltip: 'Clear Due date',
              onPressed: () => onChanged(null),
            ),
    );
  }
}
