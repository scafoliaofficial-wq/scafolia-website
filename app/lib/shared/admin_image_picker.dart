import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/media/file_picker.dart';
import '../core/media/image_validation.dart';
import '../core/media/media_repository.dart';
import '../core/media/upload_pipeline.dart';

final imageUploadPipelineProvider = Provider<ImageUploadPipeline>(
  (ref) => ImageUploadPipeline(repository: ref.watch(mediaRepositoryProvider)),
);

/// Button that lets the admin choose an image, then validates, compresses and
/// uploads it, showing the picture and the current step. Calls [onUploaded]
/// with the result; the page then shows the photo itself (see `AdminPhoto`).
/// Give [onPreview] to show the photo in the page's own frame from the start.
class AdminImagePicker extends ConsumerStatefulWidget {
  const AdminImagePicker({
    super.key,
    required this.bucket,
    required this.folder,
    required this.onUploaded,
    this.label = 'Upload image',
    this.onPreview,
    this.uploadedNote,
    this.picker,
  });

  final MediaBucket bucket;
  final String folder;

  /// If this returns a future, the preview stays until it is done.
  final FutureOr<void> Function(UploadedMedia) onUploaded;
  final String label;

  /// Gets the photo while it uploads, then null once [onUploaded] is done or
  /// the upload failed. When set, this widget does not draw the photo itself.
  final ValueChanged<Uint8List?>? onPreview;

  /// Shown after an upload, e.g. what to do to keep the photo.
  final String? uploadedNote;

  /// Replaceable in tests; defaults to the browser file dialog.
  final ImagePickerFn? picker;

  @override
  ConsumerState<AdminImagePicker> createState() => _AdminImagePickerState();
}

class _AdminImagePickerState extends ConsumerState<AdminImagePicker> {
  UploadStage? _stage;
  Uint8List? _preview;
  bool _uploaded = false;
  String? _error;

  bool get _busy => _stage != null;

  String _stageText(UploadStage s) => switch (s) {
    UploadStage.validating => 'Checking image…',
    UploadStage.reading => 'Reading file…',
    UploadStage.compressing => 'Preparing…',
    UploadStage.uploading => 'Uploading…',
  };

  void _showPreview(Uint8List? bytes) {
    if (!mounted) return;
    setState(() => _preview = bytes);
    widget.onPreview?.call(bytes);
  }

  Future<void> _pick() async {
    setState(() {
      _error = null;
      _uploaded = false;
    });
    final pipeline = ref.read(imageUploadPipelineProvider);
    try {
      final file = await (widget.picker ?? pickImageFile)();
      if (file == null) return; // cancelled
      final result = await pipeline.run(
        file,
        bucket: widget.bucket,
        folder: widget.folder,
        onStage: (s) {
          if (mounted) setState(() => _stage = s);
        },
        onPreview: _showPreview,
      );
      if (!mounted) return;
      await widget.onUploaded(result);
      if (mounted) setState(() => _uploaded = true);
    } on ImageValidationException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      // Raw exception text is not useful to the admin; keep it generic.
      if (mounted) {
        setState(
          () => _error = 'Upload failed. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _stage = null);
      if (_preview != null) _showPreview(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stage = _stage;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_preview != null && widget.onPreview == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 200,
                  maxHeight: 200,
                ),
                child: Image.memory(
                  _preview!,
                  key: const Key('upload-preview'),
                  semanticLabel: 'Photo being uploaded',
                  opacity: const AlwaysStoppedAnimation(0.6),
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        OutlinedButton.icon(
          onPressed: _busy ? null : _pick,
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.upload),
          label: Text(stage == null ? widget.label : _stageText(stage)),
        ),
        if (_uploaded && widget.uploadedNote != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(widget.uploadedNote!),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }
}
