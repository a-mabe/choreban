import 'package:choreban/connection/address_store.dart';

/// An [AddressStore] that keeps the address in memory.
class InMemoryAddressStore implements AddressStore {
  InMemoryAddressStore([this.address]);

  Uri? address;

  @override
  Future<Uri?> load() async => address;

  @override
  Future<void> save(Uri address) async => this.address = address;
}
