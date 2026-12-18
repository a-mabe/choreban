import 'package:flutter/material.dart';

import '../api/choreban_api.dart';

/// Picks a Chore's Assignee: "No Assignee" or one of the Household's current
/// Members, loaded from the server.
///
/// A Chore whose Assignee is a Former Member (only possible in Done) shows
/// them as "Sam (left)", but they can't be picked.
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

  /// Whether the current Members have loaded, so an Assignee missing from
  /// them is known to be a Former Member.
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    try {
      final members = await widget.api.getMembers();
      if (mounted) {
        setState(() {
          _members = members;
          _loaded = true;
        });
      }
    } on HouseholdUnreachable {
      // Keep offering what we have; saving reports the connection problem.
    } on ChorebanApiException {
      // Same.
    }
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.initial;
    // The Chore's own Assignee is shown even before the Members arrive. Once
    // they have, an Assignee not among them is a Former Member: shown, but
    // not a choice.
    final ownAssignee =
        initial != null && !_members.any((m) => m.id == initial.id)
        ? initial
        : null;
    final left = ownAssignee != null && _loaded;
    return DropdownButtonFormField<int?>(
      initialValue: initial?.id,
      decoration: const InputDecoration(labelText: 'Assignee'),
      items: [
        const DropdownMenuItem(value: null, child: Text('No Assignee')),
        for (final m in _members)
          DropdownMenuItem(value: m.id, child: Text(m.name)),
        if (ownAssignee != null)
          DropdownMenuItem(
            value: ownAssignee.id,
            enabled: !left,
            child: Text(left ? '${ownAssignee.name} (left)' : ownAssignee.name),
          ),
      ],
      onChanged: widget.onChanged,
    );
  }
}
