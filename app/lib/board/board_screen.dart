import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../api/choreban_api.dart';
import '../connection/household_unreachable_view.dart';
import '../connection/load_error_view.dart';
import '../history/history_screen.dart';
import '../members/members_screen.dart';
import '../chores/add_chore_screen.dart';
import '../chores/chore_details.dart';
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

  /// The server's message when loading failed with an error response.
  String? _loadError;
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
      floatingActionButton: board == null || _unreachable || _loadError != null
          ? null
          : FloatingActionButton(
              tooltip: 'Add Chore',
              onPressed: _addChore,
              child: const Icon(Icons.add),
            ),
      body: _unreachable
          ? HouseholdUnreachableView(onRetry: _load)
          : _loadError != null
          ? LoadErrorView(message: _loadError!, onRetry: _load)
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
    // Dropping anywhere in the column outside its Chores puts the Chore at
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
        // Room below the Chores to drop a Chore at the bottom.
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

/// A Chore on the Board that can be picked up and dropped elsewhere, and that
/// other Chores can be dropped on. With a mouse or trackpad it drags straight
/// away; on a touch screen it needs a long press, so swiping still scrolls.
/// Either way a tap or click still opens the editor.
///
/// A Chore dropped on it takes its place: it lands above it, or below it when
/// dragged down from higher in the same column. Either way its new position
/// is this Chore's index.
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
          builder: (context, constraints) => _PickUp<_DraggedChore>(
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
                        DueDateLine(due, overdue: chore.overdue),
                      if (chore.assignee case final assignee?)
                        AssigneeName(assignee),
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
              PopupMenuButton<ChoreColumn>(
                icon: const Icon(Icons.more_vert),
                tooltip: 'Move: ${chore.title}',
                onSelected: onMove,
                itemBuilder: (context) => [
                  for (final column in ChoreColumn.values)
                    if (column != chore.column)
                      PopupMenuItem(
                        value: column,
                        child: Text('Move to ${column.label}'),
                      ),
                ],
              ),
            ],
          ),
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

/// Picks up [child] for dragging: straight away with a mouse or trackpad, or
/// after a long press on a touch screen (so swiping still scrolls the Board).
class _PickUp<T extends Object> extends StatelessWidget {
  const _PickUp({
    required this.data,
    required this.feedback,
    required this.childWhenDragging,
    required this.child,
  });

  final T data;
  final Widget feedback;
  final Widget childWhenDragging;
  final Widget child;

  @override
  Widget build(BuildContext context) => _DeviceDraggable<T>(
    devices: const {PointerDeviceKind.touch, PointerDeviceKind.stylus},
    delayed: true,
    data: data,
    feedback: feedback,
    childWhenDragging: childWhenDragging,
    child: _DeviceDraggable<T>(
      devices: const {PointerDeviceKind.mouse, PointerDeviceKind.trackpad},
      delayed: false,
      data: data,
      feedback: feedback,
      childWhenDragging: childWhenDragging,
      child: child,
    ),
  );
}

/// A [Draggable] that only responds to [devices], starting after a long press
/// when [delayed] and straight away otherwise.
class _DeviceDraggable<T extends Object> extends Draggable<T> {
  const _DeviceDraggable({
    required this.devices,
    required this.delayed,
    required super.data,
    required super.feedback,
    required super.childWhenDragging,
    required super.child,
  });

  final Set<PointerDeviceKind> devices;
  final bool delayed;

  @override
  MultiDragGestureRecognizer createRecognizer(
    GestureMultiDragStartCallback onStart,
  ) {
    final recognizer = delayed
        ? DelayedMultiDragGestureRecognizer(supportedDevices: devices)
        : ImmediateMultiDragGestureRecognizer(supportedDevices: devices);
    return recognizer..onStart = onStart;
  }
}
