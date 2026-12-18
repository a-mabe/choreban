import 'package:flutter/material.dart';

import '../api/choreban_api.dart';
import '../connection/household_unreachable_view.dart';
import '../members/members_screen.dart';
import '../chores/add_chore_screen.dart';
import '../chores/edit_chore_screen.dart';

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

  void _openMembers() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => MembersScreen(api: widget.api),
      ),
    );
  }

  Future<void> _addChore() async {
    final created = await Navigator.of(context).push<Chore>(
      MaterialPageRoute(builder: (_) => AddChoreScreen(api: widget.api)),
    );
    if (created != null) await _load();
  }

  Future<void> _editChore(Chore chore) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditChoreScreen(api: widget.api, chore: chore),
      ),
    );
    if (changed ?? false) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final board = _board;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Choreban'),
        actions: [
          IconButton(
            icon: const Icon(Icons.people),
            tooltip: 'Members',
            onPressed: _openMembers,
          ),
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
          ? HouseholdUnreachableView(onRetry: _load)
          : board == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final column in board.columns)
                    Expanded(child: _ColumnView(column, onOpen: _editChore)),
                ],
              ),
            ),
    );
  }
}

class _ColumnView extends StatelessWidget {
  const _ColumnView(this.column, {required this.onOpen});

  final BoardColumn column;

  /// Opens a Chore in the editor.
  final void Function(Chore chore) onOpen;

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
          _ChoreCard(chore, onTap: () => onOpen(chore)),
      ],
    );
  }
}

class _ChoreCard extends StatelessWidget {
  const _ChoreCard(this.chore, {required this.onTap});

  final Chore chore;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(chore.title),
        ),
      ),
    );
  }
}
