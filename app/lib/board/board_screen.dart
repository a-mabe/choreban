import 'package:flutter/material.dart';

import '../api/choreban_api.dart';
import '../chores/add_chore_screen.dart';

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

  Future<void> _moveChore(Chore chore, ChoreColumn to) async {
    String? error;
    try {
      await widget.api.moveChore(chore.id, to: to);
    } on ChorebanApiException catch (e) {
      error = e.message;
    } on HouseholdUnreachable {
      error = "Can't reach the Household.";
    }
    if (error != null && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
    await _load();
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
                    Expanded(child: _ColumnView(column, onMove: _moveChore)),
                ],
              ),
            ),
    );
  }
}

class _ColumnView extends StatelessWidget {
  const _ColumnView(this.column, {required this.onMove});

  final BoardColumn column;
  final void Function(Chore chore, ChoreColumn to) onMove;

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
          _ChoreCard(chore, onMove: (to) => onMove(chore, to)),
      ],
    );
  }
}

class _ChoreCard extends StatelessWidget {
  const _ChoreCard(this.chore, {required this.onMove});

  final Chore chore;
  final void Function(ChoreColumn to) onMove;

  @override
  Widget build(BuildContext context) {
    final quickMove = _QuickMove.from(chore.column);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(chore.title),
              ),
            ),
            if (quickMove != null)
              IconButton(
                icon: Icon(quickMove.icon),
                tooltip: '${quickMove.label}: ${chore.title}',
                onPressed: () => onMove(quickMove.to),
              ),
          ],
        ),
      ),
    );
  }
}

/// The quick move from a column to the next one, without dragging. Done is
/// the last column, so it has none.
class _QuickMove {
  const _QuickMove(this.label, this.icon, this.to);

  final String label;
  final IconData icon;
  final ChoreColumn to;

  static _QuickMove? from(ChoreColumn column) => switch (column) {
    ChoreColumn.todo => const _QuickMove(
      'Start',
      Icons.play_arrow,
      ChoreColumn.doing,
    ),
    ChoreColumn.doing => const _QuickMove(
      'Mark done',
      Icons.check,
      ChoreColumn.done,
    ),
    ChoreColumn.done => null,
  };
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
