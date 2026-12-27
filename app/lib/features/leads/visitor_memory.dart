import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'visitor_storage_stub.dart'
    if (dart.library.js_interop) 'visitor_storage_web.dart'
    as storage;

/// Remembers, in this browser only, whether the visitor has seen the visitor
/// form or already sent their details.
class VisitorMemory {
  VisitorMemory({
    String? Function()? read,
    void Function(String)? write,
    DateTime Function()? now,
  }) : _read = read ?? storage.read,
       _write = write ?? storage.write,
       _now = now ?? DateTime.now;

  final String? Function() _read;
  final void Function(String) _write;
  final DateTime Function() _now;

  /// Used as well as the browser's storage, which may be switched off.
  String? _latest;

  static const _sent = 'sent';

  /// True unless details were sent, or the form was shown within [pause].
  bool mayAsk(Duration pause) {
    final v = _latest ?? _read();
    if (v == _sent) return false;
    final shown = int.tryParse(v ?? '');
    return shown == null ||
        _now().millisecondsSinceEpoch - shown >= pause.inMilliseconds;
  }

  void markShown() => _save('${_now().millisecondsSinceEpoch}');
  void markSent() => _save(_sent);

  void _save(String v) {
    _latest = v;
    _write(v);
  }
}

final visitorMemoryProvider = Provider<VisitorMemory>((_) => VisitorMemory());
