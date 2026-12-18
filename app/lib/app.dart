import 'package:flutter/material.dart';

import 'api/choreban_api.dart';
import 'board/board_screen.dart';
import 'connection/address_store.dart';
import 'connection/server_address_screen.dart';

/// Makes the API client for a server address.
typedef Connect = ChorebanApi Function(Uri address);

/// The Choreban app.
///
/// On the web, [webOrigin] is the address the app was served from and is
/// always used. On iOS and Android it is null, and the server address comes
/// from [addressStore], asking the Member for it on first launch.
class ChorebanApp extends StatelessWidget {
  const ChorebanApp({
    super.key,
    required this.connect,
    required this.addressStore,
    this.webOrigin,
  });

  final Connect connect;
  final AddressStore addressStore;
  final Uri? webOrigin;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Choreban',
      theme: ThemeData(colorSchemeSeed: Colors.teal),
      home: _Home(app: this),
    );
  }
}

class _Home extends StatefulWidget {
  const _Home({required this.app});

  final ChorebanApp app;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  bool _loading = true;
  Uri? _address;
  ChorebanApi? _api;

  @override
  void initState() {
    super.initState();
    _loadAddress();
  }

  Future<void> _loadAddress() async {
    final address =
        widget.app.webOrigin ?? await widget.app.addressStore.load();
    if (mounted) {
      setState(() {
        _use(address);
        _loading = false;
      });
    }
  }

  void _use(Uri? address) {
    _address = address;
    _api = address == null ? null : widget.app.connect(address);
  }

  Future<void> _connected(Uri address) async {
    await widget.app.addressStore.save(address);
    if (mounted) setState(() => _use(address));
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ServerAddressScreen(
          connect: widget.app.connect,
          current: _address,
          onConnected: (address) async {
            await _connected(address);
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final api = _api;
    if (api == null) {
      return ServerAddressScreen(
        connect: widget.app.connect,
        onConnected: _connected,
      );
    }
    return BoardScreen(
      key: ValueKey(_address),
      api: api,
      onOpenSettings: widget.app.webOrigin == null ? _openSettings : null,
    );
  }
}
