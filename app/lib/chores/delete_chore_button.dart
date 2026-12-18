import 'package:flutter/material.dart';

import '../api/choreban_api.dart';

/// A button that deletes [chore] permanently after the Member confirms.
///
/// Calls [onDeleted] once the Chore is gone (including when another Member
/// already deleted it). Self-contained so the Chore editor can host it too.
class DeleteChoreButton extends StatelessWidget {
  const DeleteChoreButton({
    super.key,
    required this.api,
    required this.chore,
    required this.onDeleted,
  });

  final ChorebanApi api;
  final Chore chore;
  final VoidCallback onDeleted;

  Future<void> _delete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this Chore?'),
        content: Text(
          '"${chore.title}" will be gone for good. '
          "It won't go to the History.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await api.deleteChore(chore.id);
      onDeleted();
    } on ChorebanApiException catch (e) {
      if (e.statusCode == 404) {
        onDeleted();
      } else {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      }
    } on HouseholdUnreachable {
      messenger.showSnackBar(
        const SnackBar(content: Text("Can't reach the Household.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.delete_outline),
      tooltip: 'Delete Chore',
      onPressed: () => _delete(context),
    );
  }
}
