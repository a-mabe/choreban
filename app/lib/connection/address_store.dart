import 'package:shared_preferences/shared_preferences.dart';

/// Where the native app keeps the server address between launches.
abstract interface class AddressStore {
  /// The saved address, or null if none has been saved yet.
  Future<Uri?> load();

  Future<void> save(Uri address);
}

/// [AddressStore] backed by the device's shared preferences.
class SharedPreferencesAddressStore implements AddressStore {
  static const _key = 'serverAddress';

  @override
  Future<Uri?> load() async {
    final saved = (await SharedPreferences.getInstance()).getString(_key);
    return saved == null ? null : Uri.parse(saved);
  }

  @override
  Future<void> save(Uri address) async =>
      (await SharedPreferences.getInstance()).setString(_key, '$address');
}
