import 'package:web/web.dart' as web;

const _key = 'sf-visitor-form';

// Reading or writing throws when the browser blocks storage.
String? read([String key = _key]) {
  try {
    return web.window.localStorage.getItem(key);
  } catch (_) {
    return null;
  }
}

void write(String value, [String key = _key]) {
  try {
    web.window.localStorage.setItem(key, value);
  } catch (_) {}
}
