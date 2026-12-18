import 'package:flutter/material.dart';

import '../api/choreban_api.dart';

/// Shared pieces of how a Chore is shown, on the Board and in the History.

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// A day as Members read it everywhere in the app, such as "3 Mar 2026".
String formatDay(DateTime day) =>
    '${day.day} ${_months[day.month - 1]} ${day.year}';

/// A Chore's Due date, and "Overdue" once it has passed.
class DueDateLine extends StatelessWidget {
  const DueDateLine(this.due, {super.key, required this.overdue});

  final DateTime due;
  final bool overdue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      color: overdue ? theme.colorScheme.onErrorContainer : null,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 8,
        children: [
          Text('Due ${formatDay(due)}', style: style),
          if (overdue)
            Text(
              'Overdue',
              style: style?.copyWith(fontWeight: FontWeight.bold),
            ),
        ],
      ),
    );
  }
}

/// A Chore's Assignee, by name.
class AssigneeName extends StatelessWidget {
  const AssigneeName(this.assignee, {super.key});

  final Member assignee;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      children: [
        Icon(Icons.person, size: 16, color: Theme.of(context).hintColor),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            assignee.name,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    ),
  );
}
