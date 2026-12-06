import 'package:web/web.dart' as web;

import 'cart_storage.dart';

class _LocalCartStorage implements CartStorage {
  @override
  String? read() {
    try {
      return web.window.localStorage.getItem(cartStorageKey);
    } catch (_) {
      return null;
    }
  }

  @override
  void write(String value) {
    try {
      web.window.localStorage.setItem(cartStorageKey, value);
    } catch (_) {
      // Storage blocked or full: keep working without saving.
    }
  }
}

CartStorage createCartStorage() => _LocalCartStorage();
