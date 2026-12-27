import 'package:web/web.dart' as web;

const _key = 'sf-visitor-form';

// Reading or writing throws when the browser blocks storage.
String? read() {
  try {
    return web.window.localStorage.getItem(_key);
  } catch (_) {
    return null;
  }
}

void write(String value) {
  try {
    web.window.localStorage.setItem(_key, value);
  } catch (_) {}
}
