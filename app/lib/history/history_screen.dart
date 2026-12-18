import 'package:flutter/material.dart';

import '../api/choreban_api.dart';
import '../chores/chore_details.dart';
import '../chores/delete_chore_button.dart';
import '../connection/household_unreachable_view.dart';
import '../connection/load_error_view.dart';

/// The History: Chores that have been in Done for 7 days, newest finished
/// first.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.api});

  final ChorebanApi api;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Chore>? _chores;
  bool _unreachable = false;

  /// The server's message when loading failed with an error response.
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final chores = await widget.api.getHistory();
      if (mounted) {
        setState(() {
          _chores = chores;
          _unreachable = false;
          _loadError = null;
        });
      }
    } on ChorebanApiException catch (e) {
      if (mounted) {
        setState(() {
          _unreachable = false;
          _loadError = e.message;
        });
      }
    } on HouseholdUnreachable {
      if (mounted) setState(() => _unreachable = true);
    }
  }

  /// Puts [chore] back at the top of To do. If another Member already
  /// restored or deleted it, shows the server's message; either way the
  /// History is reloaded.
  Future<void> _restore(Chore chore) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.api.restoreChore(chore.id);
      messenger.showSnackBar(
        SnackBar(content: Text('"${chore.title}" is back in To do.')),
      );
    } on ChorebanApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } on HouseholdUnreachable {
      messenger.showSnackBar(
        const SnackBar(content: Text("Can't reach the Household.")),
      );
      return;
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final chores = _chores;
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: _unreachable
          ? HouseholdUnreachableView(onRetry: _load)
          : _loadError != null
          ? LoadErrorView(message: _loadError!, onRetry: _load)
          : chores == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: chores.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Nothing in the History yet.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    )
                  : ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        for (final chore in chores)
                          HistoryChoreTile(
                            chore,
                            actions: [
                              IconButton(
                                icon: const Icon(Icons.undo),
                                tooltip: 'Restore: ${chore.title}',
                                onPressed: () => _restore(chore),
                              ),
                              DeleteChoreButton(
                                api: widget.api,
                                chore: chore,
                                onDeleted: _load,
                              ),
                            ],
                          ),
                      ],
                    ),
            ),
    );
  }
}

/// One History Chore: its title, notes, Due date, Assignee (a Former Member
/// included) and when it was finished, with
/// [actions] (such as restore and delete) beside it.
class HistoryChoreTile extends StatelessWidget {
  const HistoryChoreTile(this.chore, {super.key, this.actions = const []});

  final Chore chore;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final finishedAt = chore.movedIntoDoneAt;
    final muted = Theme.of(context).textTheme.bodySmall;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _details(context, finishedAt, muted)),
            ...actions,
          ],
        ),
      ),
    );
  }

  Widget _details(
    BuildContext context,
    DateTime? finishedAt,
    TextStyle? muted,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(chore.title, style: Theme.of(context).textTheme.titleMedium),
      if (chore.notes.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(chore.notes),
      ],
      if (chore.dueDate case final due?)
        DueDateLine(due, overdue: chore.overdue),
      if (chore.assignee case final assignee?) AssigneeName(assignee),
      if (finishedAt != null) ...[
        const SizedBox(height: 4),
        Text('Finished ${formatDay(finishedAt.toLocal())}', style: muted),
      ],
    ],
  );
}
