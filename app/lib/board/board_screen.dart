import 'package:flutter/material.dart';

import '../api/choreban_api.dart';
import '../connection/household_unreachable_view.dart';
import '../history/history_screen.dart';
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

  /// Opens the Members screen, then reloads the Board so renamed Members
  /// show on their Chores.
  Future<void> _openMembers() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => MembersScreen(api: widget.api),
      ),
    );
    await _load();
  }

  Future<void> _openHistory() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => HistoryScreen(api: widget.api),
      ),
    );
    // A Chore restored from the History is back in To do.
    await _load();
  }

  Future<void> _addChore() async {
    final created = await Navigator.of(context).push<Chore>(
      MaterialPageRoute(builder: (_) => AddChoreScreen(api: widget.api)),
    );
    if (created != null) await _load();
  }

  /// Moves [chore] to the top of column [to], or to [position] in it.
  Future<void> _moveChore(Chore chore, ChoreColumn to, {int? position}) async {
    String? error;
    try {
      await widget.api.moveChore(chore.id, to: to, position: position);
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
            icon: const Icon(Icons.history),
            tooltip: 'History',
            onPressed: _openHistory,
          ),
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
                    Expanded(
                      child: _ColumnView(
                        column,
                        onOpen: _editChore,
                        onMove: _moveChore,
                        onDrop: (chore, position) => _moveChore(
                          chore,
                          column.column,
                          position: position,
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _ColumnView extends StatelessWidget {
  const _ColumnView(
    this.column, {
    required this.onOpen,
    required this.onMove,
    required this.onDrop,
  });

  final BoardColumn column;

  /// Opens a Chore in the editor.
  final void Function(Chore chore) onOpen;

  /// Moves a Chore to the top of another column.
  final void Function(Chore chore, ChoreColumn to) onMove;

  /// Moves a dragged Chore into this column at a zero-based position,
  /// counted without the Chore itself.
  final void Function(Chore chore, int position) onDrop;

  /// Drops [dragged] at [position], unless that is where it already is.
  void _drop(_DraggedChore dragged, int position) {
    final unmoved =
        dragged.chore.column == column.column && dragged.index == position;
    if (!unmoved) onDrop(dragged.chore, position);
  }

  @override
  Widget build(BuildContext context) {
    // Dropping anywhere in the column outside the cards puts the Chore at
    // the bottom.
    return DragTarget<_DraggedChore>(
      onAcceptWithDetails: (details) => _drop(
        details.data,
        column.chores.where((c) => c.id != details.data.chore.id).length,
      ),
      builder: (context, candidates, _) => _list(context),
    );
  }

  Widget _list(BuildContext context) {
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
        for (final (index, chore) in column.chores.indexed)
          _DraggableChore(
            _DraggedChore(chore, index),
            onDrop: _drop,
            child: _ChoreCard(
              chore,
              onTap: () => onOpen(chore),
              onMove: (to) => onMove(chore, to),
            ),
          ),
        // Room below the cards to drop a Chore at the bottom.
        const SizedBox(height: 80),
      ],
    );
  }
}

/// A Chore being dragged, and its index in the column it is dragged from.
class _DraggedChore {
  const _DraggedChore(this.chore, this.index);

  final Chore chore;
  final int index;
}

/// A Chore card that can be picked up with a long press (so a tap still
/// opens the editor), and that other Chores can be dropped on.
///
/// A Chore dropped on the card takes the card's place: it lands above the
/// card, or below it when dragged down from higher in the same column. Either
/// way its new position is the card's index.
class _DraggableChore extends StatelessWidget {
  const _DraggableChore(
    this.dragged, {
    required this.onDrop,
    required this.child,
  });

  final _DraggedChore dragged;
  final void Function(_DraggedChore dropped, int position) onDrop;
  final Widget child;

  bool _landsBelow(_DraggedChore other) =>
      other.chore.column == dragged.chore.column && other.index < dragged.index;

  @override
  Widget build(BuildContext context) {
    final marker = Container(
      height: 3,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: Theme.of(context).colorScheme.primary,
    );
    return DragTarget<_DraggedChore>(
      onWillAcceptWithDetails: (details) =>
          details.data.chore.id != dragged.chore.id,
      onAcceptWithDetails: (details) => onDrop(details.data, dragged.index),
      builder: (context, candidates, _) {
        final incoming = candidates.nonNulls.firstOrNull;
        return LayoutBuilder(
          builder: (context, constraints) => LongPressDraggable<_DraggedChore>(
            data: dragged,
            feedback: Material(
              color: Colors.transparent,
              child: SizedBox(
                width: constraints.maxWidth,
                child: Card(
                  elevation: 6,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(dragged.chore.title),
                  ),
                ),
              ),
            ),
            childWhenDragging: Opacity(opacity: 0.4, child: child),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (incoming != null && !_landsBelow(incoming)) marker,
                child,
                if (incoming != null && _landsBelow(incoming)) marker,
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ChoreCard extends StatelessWidget {
  const _ChoreCard(this.chore, {required this.onTap, required this.onMove});

  final Chore chore;
  final VoidCallback onTap;
  final void Function(ChoreColumn to) onMove;

  @override
  Widget build(BuildContext context) {
    final quickMove = _QuickMove.from(chore.column);
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: chore.overdue ? colors.errorContainer : null,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(chore.title),
                      if (chore.dueDate case final due?)
                        _DueDateLine(due, overdue: chore.overdue),
                      if (chore.assignee case final assignee?)
                        _AssigneeName(assignee),
                    ],
                  ),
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
      ),
    );
  }
}

/// A card's Due date, and "Overdue" once it has passed.
class _DueDateLine extends StatelessWidget {
  const _DueDateLine(this.due, {required this.overdue});

  final DateTime due;
  final bool overdue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      color: overdue ? theme.colorScheme.onErrorContainer : null,
    );
    final date = MaterialLocalizations.of(context).formatMediumDate(due);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 8,
        children: [
          Text('Due $date', style: style),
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

/// The Assignee's name on a Chore card.
class _AssigneeName extends StatelessWidget {
  const _AssigneeName(this.assignee);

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
