import 'package:flutter/material.dart';

import '../api/choreban_api.dart';

/// Asks for the server's address and checks it with the health endpoint
/// before handing it to [onConnected]. Native apps only.
class ServerAddressScreen extends StatefulWidget {
  const ServerAddressScreen({
    super.key,
    required this.connect,
    required this.onConnected,
    this.current,
  });

  final ChorebanApi Function(Uri address) connect;
  final void Function(Uri address) onConnected;

  /// The address in use now, when changing it from settings.
  final Uri? current;

  @override
  State<ServerAddressScreen> createState() => _ServerAddressScreenState();
}

class _ServerAddressScreenState extends State<ServerAddressScreen> {
  late final _controller = TextEditingController(
    text: widget.current?.toString() ?? '',
  );
  bool _checking = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final address = parseServerAddress(_controller.text);
    if (address == null) {
      setState(
        () =>
            _error = 'Enter the server address, like http://192.168.1.20:8080',
      );
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      await widget.connect(address).checkHealth();
    } on HouseholdUnreachable {
      if (mounted) {
        setState(() {
          _checking = false;
          _error = "Couldn't reach a Choreban server at that address.";
        });
      }
      return;
    }
    widget.onConnected(address);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Connect to your Household')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              enabled: !_checking,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: 'Server address',
                hintText: 'http://192.168.1.20:8080',
                errorText: _error,
              ),
              onSubmitted: (_) => _connect(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _checking ? null : _connect,
              child: const Text('Connect'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Turns what a Member typed into a server address, assuming `http://` when
/// no scheme is given. Returns null if it can't be an address.
Uri? parseServerAddress(String input) {
  var text = input.trim();
  if (text.isEmpty) return null;
  if (!text.contains('://')) text = 'http://$text';
  final uri = Uri.tryParse(text);
  if (uri == null || uri.host.isEmpty) return null;
  return uri.path == '/' ? uri.replace(path: '') : uri;
}
