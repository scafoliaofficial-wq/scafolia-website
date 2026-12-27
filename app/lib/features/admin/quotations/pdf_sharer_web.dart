import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'pdf_sharer.dart';

PdfSharer createPdfSharer() => _WebSharer();

class _WebSharer implements PdfSharer {
  static final _options = web.FilePropertyBag(type: 'application/pdf');

  web.File _file(Uint8List bytes, String fileName) =>
      web.File([bytes.toJS].toJS, fileName, _options);

  @override
  bool canShare(Uint8List bytes, String fileName) {
    // Computers may have a share menu too, but WhatsApp is rarely in it.
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return false;
    }
    final nav = web.window.navigator;
    if (!(nav as JSObject).has('canShare')) return false;
    return nav.canShare(web.ShareData(files: [_file(bytes, fileName)].toJS));
  }

  @override
  Future<ShareResult> share(
    Uint8List bytes,
    String fileName,
    String text,
  ) async {
    try {
      await web.window.navigator
          .share(
            web.ShareData(files: [_file(bytes, fileName)].toJS, text: text),
          )
          .toDart;
      return ShareResult.shared;
    } catch (e) {
      // The browser reports a closed share menu as an "AbortError".
      return '$e'.contains('AbortError')
          ? ShareResult.cancelled
          : ShareResult.failed;
    }
  }

  @override
  void download(Uint8List bytes, String fileName) {
    final url = web.URL.createObjectURL(_file(bytes, fileName));
    final a = web.HTMLAnchorElement()
      ..href = url
      ..download = fileName;
    web.document.body!.append(a);
    a.click();
    a.remove();
    _release(url);
  }

  @override
  void view(Uint8List bytes) {
    final url = web.URL.createObjectURL(_file(bytes, 'quotation.pdf'));
    web.window.open(url, '_blank');
    _release(url);
  }

  /// Frees the memory once the browser has surely picked the file up.
  void _release(String url) =>
      Timer(const Duration(minutes: 2), () => web.URL.revokeObjectURL(url));
}
