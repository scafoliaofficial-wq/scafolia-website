import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'file_picker.dart';

Future<PickedFile?> pickImageFile() =>
    _pickFile('image/jpeg,image/png,image/webp');

Future<PickedFile?> pickVideoFile() => _pickFile('video/mp4');

Future<PickedFile?> _pickFile(String accept) {
  final done = Completer<PickedFile?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = accept;

  input.onchange = ((web.Event _) {
    final files = input.files;
    final file = (files == null || files.length == 0) ? null : files.item(0);
    if (done.isCompleted) return;
    if (file == null) {
      done.complete(null);
      return;
    }
    done.complete(
      PickedFile(
        name: file.name,
        sizeBytes: file.size,
        mimeType: file.type,
        readBytes: () async {
          final buffer = await file.arrayBuffer().toDart;
          return buffer.toDart.asUint8List();
        },
      ),
    );
  }).toJS;

  // Fires when the dialog is dismissed without a choice (modern browsers).
  input.oncancel = ((web.Event _) {
    if (!done.isCompleted) done.complete(null);
  }).toJS;

  input.click();
  return done.future;
}
