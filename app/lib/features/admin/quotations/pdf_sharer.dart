import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pdf_sharer_stub.dart'
    if (dart.library.js_interop) 'pdf_sharer_web.dart';

enum ShareResult { shared, cancelled, failed }

/// Hands a finished PDF to the browser. Replaced in tests.
abstract class PdfSharer {
  /// Whether this device has a share menu that takes PDFs (phones, tablets).
  bool canShare(Uint8List bytes, String fileName);

  /// Opens the share menu. Must be called straight from a tap.
  Future<ShareResult> share(Uint8List bytes, String fileName, String text);

  void download(Uint8List bytes, String fileName);

  /// Opens the PDF in a new tab.
  void view(Uint8List bytes);
}

final pdfSharerProvider = Provider<PdfSharer>((ref) => createPdfSharer());
