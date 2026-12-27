import 'dart:typed_data';

import 'pdf_sharer.dart';

PdfSharer createPdfSharer() => _NoSharer();

/// The site only runs on the web; this keeps other builds (tests) compiling.
class _NoSharer implements PdfSharer {
  @override
  bool canShare(Uint8List bytes, String fileName) => false;
  @override
  Future<ShareResult> share(Uint8List b, String fileName, String text) async =>
      ShareResult.failed;
  @override
  void download(Uint8List bytes, String fileName) {}
  @override
  void view(Uint8List bytes) {}
}
