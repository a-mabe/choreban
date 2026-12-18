import 'package:flutter/material.dart';

import '../api/choreban_api.dart';
import '../connection/household_unreachable_view.dart';
import '../connection/load_error_view.dart';

/// The Household's current Members, where any Member can add, rename or
/// remove one.
class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key, required this.api});

  final ChorebanApi api;

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  List<Member>? _members;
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
      final members = await widget.api.getMembers();
      if (mounted) {
        setState(() {
          _members = members;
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

  Future<void> _add() async {
    final added = await showDialog<Member>(
      context: context,
      builder: (context) => _MemberNameDialog(
        title: 'Add Member',
        action: 'Add',
        save: widget.api.addMember,
      ),
    );
    if (added != null) await _load();
  }

  Future<void> _rename(Member member) async {
    final renamed = await showDialog<Member>(
      context: context,
      builder: (context) => _MemberNameDialog(
        title: 'Rename Member',
        action: 'Save',
        initialName: member.name,
        save: (name) => widget.api.renameMember(member.id, name),
      ),
    );
    if (renamed != null) await _load();
  }

  /// After confirming, makes [member] a Former Member. If another Member
  /// already removed them (404), the list just reloads.
  Future<void> _remove(Member member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${member.name}?'),
        content: Text(
          "${member.name}'s To do and Doing Chores will have no Assignee. "
          'Chores in Done and the History keep their name.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.api.removeMember(member.id);
    } on ChorebanApiException catch (e) {
      if (e.statusCode != 404) {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      }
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
    final members = _members;
    return Scaffold(
      appBar: AppBar(title: const Text('Members')),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add Member',
        onPressed: _add,
        child: const Icon(Icons.person_add),
      ),
      body: _unreachable
          ? HouseholdUnreachableView(onRetry: _load)
          : _loadError != null
          ? LoadErrorView(message: _loadError!, onRetry: _load)
          : members == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                for (final m in members)
                  ListTile(
                    title: Text(m.name),
                    trailing: IconButton(
                      tooltip: 'Remove ${m.name}',
                      icon: const Icon(Icons.person_remove),
                      onPressed: () => _remove(m),
                    ),
                    onTap: () => _rename(m),
                  ),
              ],
            ),
    );
  }
}

/// Asks for a Member's name and saves it with [save], showing the server's
/// error (such as an empty name) and staying open until saving succeeds.
/// Pops with the saved Member.
class _MemberNameDialog extends StatefulWidget {
  const _MemberNameDialog({
    required this.title,
    required this.action,
    required this.save,
    this.initialName = '',
  });

  final String title;
  final String action;
  final Future<Member> Function(String name) save;
  final String initialName;

  @override
  State<_MemberNameDialog> createState() => _MemberNameDialogState();
}

class _MemberNameDialogState extends State<_MemberNameDialog> {
  late final _name = TextEditingController(text: widget.initialName);
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final member = await widget.save(_name.text);
      if (mounted) Navigator.of(context).pop(member);
    } on ChorebanApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on HouseholdUnreachable {
      if (mounted) setState(() => _error = "Can't reach the Household.");
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _name,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: 'Name', errorText: _error),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(widget.action),
        ),
      ],
    );
  }
}
