import 'cart_storage_stub.dart'
    if (dart.library.js_interop) 'cart_storage_web.dart'
    as impl;

/// Where the cart is saved between visits. Never throws: if storage is
/// unavailable (private browsing, blocked cookies, full disk) the cart just
/// is not remembered.
abstract class CartStorage {
  String? read();
  void write(String value);
}

/// Keeps the value in memory only. Used in tests and on non-web platforms.
class MemoryCartStorage implements CartStorage {
  MemoryCartStorage([this.value]);

  String? value;
  int writes = 0;

  @override
  String? read() => value;

  @override
  void write(String v) {
    value = v;
    writes++;
  }
}

const cartStorageKey = 'goldfish_cart_v1';

/// The browser's localStorage on web, memory elsewhere.
CartStorage createDefaultCartStorage() => impl.createCartStorage();
