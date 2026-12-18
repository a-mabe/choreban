import 'package:flutter/material.dart';

import '../api/choreban_api.dart';

/// Picks a Chore's Assignee: "No Assignee" or one of the Household's current
/// Members, loaded from the server.
class AssigneePicker extends StatefulWidget {
  const AssigneePicker({
    super.key = const Key('assignee-picker'),
    required this.api,
    this.initial,
    required this.onChanged,
  });

  final ChorebanApi api;

  /// The Assignee shown at first; null for "No Assignee".
  final Member? initial;

  /// Called with the picked Member's id, or null for "No Assignee".
  final ValueChanged<int?> onChanged;

  @override
  State<AssigneePicker> createState() => _AssigneePickerState();
}

class _AssigneePickerState extends State<AssigneePicker> {
  List<Member> _members = const [];

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    try {
      final members = await widget.api.getMembers();
      if (mounted) setState(() => _members = members);
    } on HouseholdUnreachable {
      // Keep offering what we have; saving reports the connection problem.
    } on ChorebanApiException {
      // Same.
    }
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.initial;
    // The Chore's own Assignee stays selectable until the Members arrive, so
    // the picker can show it from the start.
    final options = [
      ..._members,
      if (initial != null && !_members.any((m) => m.id == initial.id)) initial,
    ];
    return DropdownButtonFormField<int?>(
      initialValue: initial?.id,
      decoration: const InputDecoration(labelText: 'Assignee'),
      items: [
        const DropdownMenuItem(value: null, child: Text('No Assignee')),
        for (final m in options)
          DropdownMenuItem(value: m.id, child: Text(m.name)),
      ],
      onChanged: widget.onChanged,
    );
  }
}
