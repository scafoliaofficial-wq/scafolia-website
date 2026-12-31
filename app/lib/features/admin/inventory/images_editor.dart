import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/media/file_picker.dart';
import '../../../core/media/media_repository.dart';
import '../../../shared/admin_image_picker.dart';
import '../../../shared/admin_photo.dart';
import '../../../shared/state_views.dart';
import 'admin_inventory_repository.dart';
import 'item_image_model.dart';

/// Upload, reorder, choose the main photo of, and delete photos of a saved item (INV-04).
/// Every action is saved straight away; there is no separate Save button.
class ImagesEditor extends ConsumerStatefulWidget {
  const ImagesEditor({super.key, required this.itemId, this.picker});

  final String itemId;

  /// Replaceable in tests; defaults to the browser file dialog.
  final ImagePickerFn? picker;

  @override
  ConsumerState<ImagesEditor> createState() => _ImagesEditorState();
}

class _ImagesEditorState extends ConsumerState<ImagesEditor> {
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      ref.invalidate(adminImagesProvider(widget.itemId));
    } on ItemSaveException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  AdminInventoryRepository get _repo =>
      ref.read(adminInventoryRepositoryProvider);

  Future<void> _confirmDelete(AdminImage image, List<AdminImage> all) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this photo?'),
        content: const Text('It will no longer show on the item.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(
      () => _repo.removeImage(image.id, ImageOrder.remove(all, image.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final images = ref.watch(adminImagesProvider(widget.itemId));
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Photos', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        const Text(
          'The starred photo is the main one shown on cards. Changes save immediately.',
        ),
        const SizedBox(height: 12),
        images.when(
          loading: () => const SizedBox(height: 120, child: LoadingView()),
          error: (_, _) => SizedBox(
            height: 240,
            child: ErrorView(
              message: 'Could not load photos.',
              onRetry: () => ref.invalidate(adminImagesProvider(widget.itemId)),
            ),
          ),
          data: (list) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('No photos yet.'),
                ),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (var i = 0; i < list.length; i++) _tile(context, list, i),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: AdminImagePicker(
                  bucket: MediaBucket.publicMedia,
                  folder: 'items',
                  label: 'Upload photo',
                  picker: widget.picker,
                  onUploaded: (up) async {
                    await _run(
                      () => _repo.addImage(widget.itemId, up.path, list),
                    );
                    if (!mounted) return;
                    // Keep the preview until the photo is in the list above.
                    try {
                      await ref.read(adminImagesProvider(widget.itemId).future);
                    } catch (_) {
                      // The list shows its own error.
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
      ],
    );
  }

  Widget _tile(BuildContext context, List<AdminImage> list, int i) {
    final image = list[i];
    final enabled = !_busy;
    // Four 48 px icon buttons plus the card margin need 200 px.
    return SizedBox(
      width: 208,
      child: Card(
        key: Key('photo-${image.id}'),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AdminPhoto(
              path: image.path,
              label: image.alt ?? 'Photo ${i + 1}',
              fit: BoxFit.contain,
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: image.isPrimary ? 'Main photo' : 'Make main photo',
                  icon: Icon(image.isPrimary ? Icons.star : Icons.star_border),
                  onPressed: enabled && !image.isPrimary
                      ? () => _run(
                          () => _repo.saveImageOrder(
                            ImageOrder.setPrimary(list, image.id),
                          ),
                        )
                      : null,
                ),
                IconButton(
                  tooltip: 'Move earlier',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: enabled && i > 0
                      ? () => _run(
                          () => _repo.saveImageOrder(
                            ImageOrder.move(list, i, -1),
                          ),
                        )
                      : null,
                ),
                IconButton(
                  tooltip: 'Move later',
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: enabled && i < list.length - 1
                      ? () => _run(
                          () =>
                              _repo.saveImageOrder(ImageOrder.move(list, i, 1)),
                        )
                      : null,
                ),
                IconButton(
                  tooltip: 'Delete photo',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: enabled ? () => _confirmDelete(image, list) : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
