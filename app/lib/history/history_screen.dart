import 'package:flutter/material.dart';

import '../api/choreban_api.dart';
import '../connection/household_unreachable_view.dart';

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
        });
      }
    } on HouseholdUnreachable {
      if (mounted) setState(() => _unreachable = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chores = _chores;
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: _unreachable
          ? HouseholdUnreachableView(onRetry: _load)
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
                        for (final chore in chores) HistoryChoreTile(chore),
                      ],
                    ),
            ),
    );
  }
}

/// One History Chore: its title, notes and when it was finished.
class HistoryChoreTile extends StatelessWidget {
  const HistoryChoreTile(this.chore, {super.key});

  final Chore chore;

  @override
  Widget build(BuildContext context) {
    final finishedAt = chore.movedIntoDoneAt;
    final muted = Theme.of(context).textTheme.bodySmall;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(chore.title, style: Theme.of(context).textTheme.titleMedium),
            if (chore.notes.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(chore.notes),
            ],
            if (finishedAt != null) ...[
              const SizedBox(height: 4),
              Text('Finished ${formatDay(finishedAt.toLocal())}', style: muted),
            ],
          ],
        ),
      ),
    );
  }
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// A day as Members read it, such as "3 Mar 2026".
String formatDay(DateTime day) =>
    '${day.day} ${_months[day.month - 1]} ${day.year}';
