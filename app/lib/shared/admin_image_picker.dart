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
/// uploads it, showing the current step. Calls [onUploaded] with the result.
class AdminImagePicker extends ConsumerStatefulWidget {
  const AdminImagePicker({
    super.key,
    required this.bucket,
    required this.folder,
    required this.onUploaded,
    this.label = 'Upload image',
    this.picker,
  });

  final MediaBucket bucket;
  final String folder;
  final ValueChanged<UploadedMedia> onUploaded;
  final String label;

  /// Replaceable in tests; defaults to the browser file dialog.
  final ImagePickerFn? picker;

  @override
  ConsumerState<AdminImagePicker> createState() => _AdminImagePickerState();
}

class _AdminImagePickerState extends ConsumerState<AdminImagePicker> {
  UploadStage? _stage;
  String? _error;

  bool get _busy => _stage != null;

  String _stageText(UploadStage s) => switch (s) {
    UploadStage.validating => 'Checking image…',
    UploadStage.reading => 'Reading file…',
    UploadStage.compressing => 'Compressing…',
    UploadStage.uploading => 'Uploading…',
  };

  Future<void> _pick() async {
    setState(() => _error = null);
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
      );
      if (mounted) widget.onUploaded(result);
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final stage = _stage;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
