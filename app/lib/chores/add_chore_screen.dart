import 'package:flutter/material.dart';

import '../api/choreban_api.dart';
import 'assignee_picker.dart';
import 'due_date_field.dart';

/// A form to add a Chore with a title, optional notes, an optional Due date
/// and an optional Assignee. Pops with the created [Chore] once the server
/// has saved it.
class AddChoreScreen extends StatefulWidget {
  const AddChoreScreen({super.key, required this.api});

  final ChorebanApi api;

  @override
  State<AddChoreScreen> createState() => _AddChoreScreenState();
}

class _AddChoreScreenState extends State<AddChoreScreen> {
  final _title = TextEditingController();
  final _notes = TextEditingController();
  DateTime? _dueDate;
  int? _assigneeId;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    String? error;
    Chore? chore;
    try {
      chore = await widget.api.createChore(
        title: _title.text,
        notes: _notes.text,
        dueDate: _dueDate,
        assigneeId: _assigneeId,
      );
    } on ChorebanApiException catch (e) {
      error = e.message;
    } on HouseholdUnreachable {
      error = "Can't reach the Household.";
    }
    if (!mounted) return;
    if (chore != null) {
      Navigator.of(context).pop(chore);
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
      appBar: AppBar(title: const Text('Add Chore')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _title,
            autofocus: true,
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
          DueDateField(
            value: _dueDate,
            onChanged: (day) => setState(() => _dueDate = day),
          ),
          const SizedBox(height: 16),
          AssigneePicker(api: widget.api, onChanged: (id) => _assigneeId = id),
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
