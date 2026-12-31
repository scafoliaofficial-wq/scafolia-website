import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/media/file_picker.dart';
import '../../../core/media/image_processor.dart';
import '../../../core/media/media_repository.dart';
import '../../../core/media/recent_uploads.dart';
import '../../../core/media/video_poster.dart';
import '../../../core/media/video_upload.dart';
import '../../../shared/admin_image_picker.dart';
import '../../../shared/admin_photo.dart';
import '../../../shared/state_views.dart';
import '../../gallery/gallery_models.dart';
import '../widgets/admin_list_tile.dart';
import '../widgets/admin_reorder_list.dart';
import 'admin_cms_models.dart' show validateMaxLength;
import 'admin_cms_repository.dart';
import '../../../core/touch_text_menu.dart';

/// Folder in `public-media`; the database only accepts uploads inside it.
const _folder = 'gallery';

/// Longest side of the small picture shown in the public grid.
const _thumbnailSize = 640;

typedef GalleryThumbnail = ({String? path, double ratio});

/// Makes and uploads the small copy of a picture that was just uploaded, and
/// measures its shape. Replaceable in tests.
final galleryThumbnailProvider =
    Provider<Future<GalleryThumbnail> Function(String imagePath)>(
      (ref) => (imagePath) async {
        final small = await compressImage(
          RecentUploads.of(imagePath)!,
          maxDimension: _thumbnailSize,
        );
        final up = await ref
            .read(mediaRepositoryProvider)
            .upload(
              bucket: MediaBucket.publicMedia,
              folder: _folder,
              bytes: small.bytes,
              mimeType: small.mimeType,
            );
        return (path: up.path, ratio: small.width / small.height);
      },
    );

/// `/admin/cms/gallery`: the photos and videos on the public Gallery page.
class GalleryAdminPage extends ConsumerStatefulWidget {
  const GalleryAdminPage({
    super.key,
    this.picker,
    this.videoPicker,
    this.capturePoster,
  });

  /// Replaceable in tests; default to the browser's own.
  final ImagePickerFn? picker;
  final ImagePickerFn? videoPicker;
  final VideoPosterFn? capturePoster;

  @override
  ConsumerState<GalleryAdminPage> createState() => _GalleryAdminPageState();
}

class _GalleryAdminPageState extends ConsumerState<GalleryAdminPage> {
  bool _busy = false;

  void _toast(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _run(Future<void> Function() action, [String? done]) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (done != null && mounted) _toast(done);
    } on CmsAdminException catch (e) {
      if (mounted) _toast(e.message);
    } finally {
      ref.invalidate(adminGalleryProvider);
      refreshPublicGallery(ref);
      if (mounted) await waitForReload(ref, adminGalleryProvider);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(List<GalleryItem> all, {GalleryItem? existing}) async {
    final draft = await showDialog<GalleryDraft>(
      context: context,
      builder: (_) => _GalleryDialog(
        existing: existing,
        picker: widget.picker,
        videoPicker: widget.videoPicker ?? pickVideoFile,
        capturePoster: widget.capturePoster ?? captureVideoPoster,
      ),
    );
    if (draft == null || !mounted) return;
    final repo = ref.read(adminCmsRepositoryProvider);
    await _run(
      () => existing == null
          // New ones go first: the public page starts with only 24.
          ? repo.addGalleryItem(
              draft,
              sortOrder: all.isEmpty
                  ? 0
                  : all
                            .map((g) => g.sortOrder)
                            .reduce((a, b) => a < b ? a : b) -
                        1,
            )
          : repo.updateGalleryItem(existing.name, draft),
      existing == null ? 'Added to the gallery.' : 'Gallery item saved.',
    );
  }

  Future<void> _delete(GalleryItem g) async {
    final kind = g.isVideo ? 'video' : 'photo';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete this $kind?'),
        content: Text(
          '${g.caption.isEmpty ? 'It' : '"${g.caption}"'} will disappear from '
          'the public Gallery page. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('delete-confirm'),
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(
      () => ref.read(adminCmsRepositoryProvider).deleteGalleryItem(g.name),
      'Deleted from the gallery.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(adminGalleryProvider);
    final repo = ref.read(adminCmsRepositoryProvider);
    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Back to content',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => context.go('/admin/cms'),
                ),
                Expanded(
                  child: Text(
                    'Gallery',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                list.maybeWhen(
                  data: (all) => FilledButton.icon(
                    key: const Key('add-gallery'),
                    icon: const Icon(Icons.add),
                    label: const Text('Add'),
                    onPressed: _busy ? null : () => _edit(all),
                  ),
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: list.when(
                loading: () => const LoadingView(),
                error: (_, _) => ErrorView(
                  message: 'Could not load the gallery.',
                  onRetry: () => ref.invalidate(adminGalleryProvider),
                ),
                data: (all) => all.isEmpty
                    ? const EmptyView(
                        message: 'The gallery is empty. Add your first photo.',
                      )
                    : AdminReorderList(
                        items: all,
                        keyOf: (g) => Key('gallery-${g.name}'),
                        onMove: _busy
                            ? null
                            : (from, to) => _run(
                                () => repo.moveGalleryItem(all, from, to),
                              ),
                        itemBuilder: (_, g, handle) => Card(
                          margin: EdgeInsets.zero,
                          child: AdminListTile(
                            leading: SizedBox(
                              width: 64,
                              height: 48,
                              child: AdminPhoto(
                                path: g.image,
                                thumbnail: g.thumbnail,
                                height: 48,
                                label: g.label,
                              ),
                            ),
                            title: Text(
                              g.caption.isEmpty ? 'No caption' : g.caption,
                            ),
                            subtitle: Text(
                              [
                                g.group.label,
                                if (g.isVideo) 'Video',
                              ].join(' · '),
                            ),
                            actions: [
                              handle,
                              IconButton(
                                tooltip: 'Edit',
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: _busy
                                    ? null
                                    : () => _edit(all, existing: g),
                              ),
                              IconButton(
                                tooltip: 'Delete',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: _busy ? null : () => _delete(g),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GalleryDialog extends ConsumerStatefulWidget {
  const _GalleryDialog({
    required this.existing,
    required this.picker,
    required this.videoPicker,
    required this.capturePoster,
  });

  final GalleryItem? existing;
  final ImagePickerFn? picker;
  final ImagePickerFn videoPicker;
  final VideoPosterFn capturePoster;

  @override
  ConsumerState<_GalleryDialog> createState() => _GalleryDialogState();
}

class _GalleryDialogState extends ConsumerState<_GalleryDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _caption = TextEditingController(text: widget.existing?.caption);
  late GalleryGroup _group = widget.existing?.group ?? GalleryGroup.tanks;
  late String? _image = widget.existing?.image;
  late String? _thumbnail = widget.existing?.thumbnail;
  late String? _video = widget.existing?.video;
  late double _ratio = widget.existing?.ratio ?? 1;
  Uint8List? _uploading;
  VideoUploadStage? _stage;
  String? _error;

  bool get _busy => _uploading != null || _stage != null;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _use(String image, {String? video}) async {
    final small = await ref.read(galleryThumbnailProvider)(image);
    if (!mounted) return;
    setState(() {
      _image = image;
      _thumbnail = small.path;
      _ratio = small.ratio;
      _video = video;
      _error = null;
    });
  }

  Future<void> _uploadVideo() async {
    setState(() => _error = null);
    try {
      final file = await widget.videoPicker();
      if (file == null || !mounted) return; // cancelled
      final up = await uploadVideo(
        file,
        repository: ref.read(mediaRepositoryProvider),
        folder: _folder,
        capturePoster: widget.capturePoster,
        onStage: (s) {
          if (mounted) setState(() => _stage = s);
        },
      );
      if (mounted) await _use(up.posterPath, video: up.videoPath);
    } on VideoValidationException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Upload failed. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _stage = null);
    }
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final image = _image;
    if (image == null) {
      setState(() => _error = 'Upload a photo or a video first');
      return;
    }
    Navigator.of(context).pop(
      GalleryDraft(
        group: _group,
        caption: _caption.text,
        image: image,
        thumbnail: _thumbnail,
        video: _video,
        ratio: _ratio,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final adding = widget.existing == null;
    return AlertDialog(
      title: Text(adding ? 'Add to gallery' : 'Edit gallery item'),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_image != null || _uploading != null)
                  AdminPhoto(
                    key: const Key('gallery-image'),
                    path: _image,
                    uploading: _uploading,
                    height: (MediaQuery.sizeOf(context).height * 0.35).clamp(
                      140,
                      260,
                    ),
                    fit: BoxFit.contain,
                    label: _video == null ? 'Gallery photo' : 'Video cover',
                  ),
                if (adding) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      IgnorePointer(
                        ignoring: _busy,
                        child: AdminImagePicker(
                          bucket: MediaBucket.publicMedia,
                          folder: _folder,
                          label: 'Upload photo',
                          picker: widget.picker,
                          onPreview: (b) => setState(() => _uploading = b),
                          onUploaded: (up) => _use(up.path),
                        ),
                      ),
                      OutlinedButton.icon(
                        key: const Key('upload-gallery-video'),
                        onPressed: _busy ? null : _uploadVideo,
                        icon: _stage == null
                            ? const Icon(Icons.video_call_outlined)
                            : const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                        label: Text(switch (_stage) {
                          null => 'Upload video',
                          VideoUploadStage.checking => 'Checking video…',
                          VideoUploadStage.cover => 'Making the cover…',
                          VideoUploadStage.uploading => 'Uploading…',
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'One photo, or one MP4 video up to 25 MB.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  key: const Key('gallery-caption'),
                  controller: _caption,
                  decoration: const InputDecoration(
                    labelText: 'Caption (optional)',
                  ),
                  validator: (v) => validateMaxLength(v, maxGalleryCaption),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<GalleryGroup>(
                  key: const Key('gallery-group'),
                  isExpanded: true,
                  initialValue: _group,
                  decoration: const InputDecoration(labelText: 'Shown under'),
                  items: [
                    for (final g in GalleryGroup.values)
                      DropdownMenuItem(value: g, child: Text(g.label)),
                  ],
                  onChanged: (v) => setState(() => _group = v ?? _group),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('gallery-save'),
          onPressed: _busy ? null : _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
