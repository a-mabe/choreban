import 'package:flutter/material.dart';

import '../api/choreban_api.dart';
import '../chores/add_chore_screen.dart';
import '../chores/delete_chore_button.dart';

/// The Household's Board: To do, Doing and Done side by side.
class BoardScreen extends StatefulWidget {
  const BoardScreen({super.key, required this.api, this.onOpenSettings});

  final ChorebanApi api;

  /// Opens the settings; null hides the settings button (on the web).
  final VoidCallback? onOpenSettings;

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  Board? _board;
  bool _unreachable = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _load);
    _load();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final board = await widget.api.getBoard();
      if (mounted) {
        setState(() {
          _board = board;
          _unreachable = false;
        });
      }
    } on HouseholdUnreachable {
      if (mounted) setState(() => _unreachable = true);
    }
  }

  Future<void> _addChore() async {
    final created = await Navigator.of(context).push<Chore>(
      MaterialPageRoute(builder: (_) => AddChoreScreen(api: widget.api)),
    );
    if (created != null) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final board = _board;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Choreban'),
        actions: [
          if (widget.onOpenSettings != null)
            IconButton(
              icon: const Icon(Icons.settings),
              tooltip: 'Settings',
              onPressed: widget.onOpenSettings,
            ),
        ],
      ),
      floatingActionButton: board == null || _unreachable
          ? null
          : FloatingActionButton(
              tooltip: 'Add Chore',
              onPressed: _addChore,
              child: const Icon(Icons.add),
            ),
      body: _unreachable
          ? _Unreachable(onRetry: _load)
          : board == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final column in board.columns)
                    Expanded(
                      child: _ColumnView(
                        column,
                        api: widget.api,
                        onChanged: _load,
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _ColumnView extends StatelessWidget {
  const _ColumnView(this.column, {required this.api, required this.onChanged});

  final BoardColumn column;
  final ChorebanApi api;

  /// Reloads the Board after a Chore changes.
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    // Each column scrolls on its own, and any of them can be pulled to
    // refresh the Board.
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            column.column.label,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        for (final chore in column.chores)
          _ChoreCard(chore, api: api, onChanged: onChanged),
      ],
    );
  }
}

class _ChoreCard extends StatelessWidget {
  const _ChoreCard(this.chore, {required this.api, required this.onChanged});

  final Chore chore;
  final ChorebanApi api;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Row(
          children: [
            Expanded(child: Text(chore.title)),
            DeleteChoreButton(api: api, chore: chore, onDeleted: onChanged),
          ],
        ),
      ),
    );
  }
}

class _Unreachable extends StatelessWidget {
  const _Unreachable({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 48),
            const SizedBox(height: 16),
            Text(
              "Can't reach the Household",
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Check that you are on the home network or Tailscale.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
