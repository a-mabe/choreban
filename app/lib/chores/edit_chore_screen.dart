import 'package:flutter/material.dart';

import '../api/choreban_api.dart';
import 'assignee_picker.dart';
import 'delete_chore_button.dart';

/// The Chore editor: change any Chore's title, notes, Due date or Assignee. Saving sends only
/// the fields the Member changed, so it doesn't overwrite another Member's
/// change to a different field. Also hosts Delete.
///
/// Pops with true if the Chore was saved or deleted, so the Board reloads.
class EditChoreScreen extends StatefulWidget {
  const EditChoreScreen({super.key, required this.api, required this.chore});

  final ChorebanApi api;

  /// The Chore as it was when the editor opened.
  final Chore chore;

  @override
  State<EditChoreScreen> createState() => _EditChoreScreenState();
}

class _EditChoreScreenState extends State<EditChoreScreen> {
  late final _title = TextEditingController(text: widget.chore.title);
  late final _notes = TextEditingController(text: widget.chore.notes);
  late DateTime? _dueDate = widget.chore.dueDate;
  late int? _assigneeId = widget.chore.assignee?.id;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// The fields that differ from the Chore as it was opened.
  ChoreEdit get _changes => ChoreEdit(
    title: _title.text == widget.chore.title ? null : _title.text,
    notes: _notes.text == widget.chore.notes ? null : _notes.text,
    dueDate: _dueDate == widget.chore.dueDate
        ? null
        : _dueDate == null
        ? const FieldUpdate.clear()
        : FieldUpdate.set(_dueDate!),
    assignee: _assigneeId == widget.chore.assignee?.id
        ? null
        : _assigneeId == null
        ? const FieldUpdate.clear()
        : FieldUpdate.set(_assigneeId!),
  );

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Due date',
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _save() async {
    final changes = _changes;
    if (changes.isEmpty) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    String? error;
    Chore? chore;
    try {
      chore = await widget.api.editChore(widget.chore.id, changes);
    } on ChorebanApiException catch (e) {
      error = e.message;
    } on HouseholdUnreachable {
      error = "Can't reach the Household.";
    }
    if (!mounted) return;
    if (chore != null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _saving = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Chore'),
        actions: [
          DeleteChoreButton(
            api: widget.api,
            chore: widget.chore,
            onDeleted: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _notes,
            minLines: 3,
            maxLines: null,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Notes'),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event),
            title: const Text('Due date'),
            subtitle: Text(switch (_dueDate) {
              final day? => MaterialLocalizations.of(
                context,
              ).formatMediumDate(day),
              null => 'None',
            }),
            onTap: _pickDueDate,
            trailing: _dueDate == null
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear),
                    tooltip: 'Clear Due date',
                    onPressed: () => setState(() => _dueDate = null),
                  ),
          ),
          const SizedBox(height: 16),
          AssigneePicker(
            api: widget.api,
            initial: widget.chore.assignee,
            onChanged: (id) => _assigneeId = id,
          ),
          if (_error case final error?) ...[
            const SizedBox(height: 16),
            Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
