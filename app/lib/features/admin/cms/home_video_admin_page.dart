import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/media/file_picker.dart';
import '../../../core/media/media_repository.dart';
import '../../../core/media/media_url.dart';
import '../../../core/media/video_poster.dart';
import '../../../core/media/video_upload.dart';
import '../../../shared/admin_image_picker.dart';
import '../../../shared/site_video.dart';
import '../../../shared/state_views.dart';
import '../../cms/home_video.dart';
import 'admin_cms_repository.dart';
import '../../../core/touch_text_menu.dart';

/// Folder in `public-media`; the database only accepts paths inside it.
const _folder = 'home';

/// `/admin/cms/home-video`: the tank video beside "What we create" on the
/// home page. Uploads are previewed here and go live only on Save.
class HomeVideoAdminPage extends ConsumerWidget {
  const HomeVideoAdminPage({
    super.key,
    this.videoPicker,
    this.imagePicker,
    this.capturePoster,
  });

  /// Replaceable in tests; default to the browser's own.
  final ImagePickerFn? videoPicker;
  final ImagePickerFn? imagePicker;
  final VideoPosterFn? capturePoster;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final video = ref.watch(adminHomeVideoProvider);
    return Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                        'Home page video',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'The video beside "What we create" on the home page. It '
                  'plays silently and repeats.',
                ),
                const SizedBox(height: 24),
                // No form until the current settings are known, so a failed
                // load can never be saved over them.
                video.when(
                  loading: () =>
                      const SizedBox(height: 200, child: LoadingView()),
                  error: (_, _) => SizedBox(
                    height: 240,
                    child: ErrorView(
                      message: 'Could not load the video settings.',
                      onRetry: () => ref.invalidate(adminHomeVideoProvider),
                    ),
                  ),
                  data: (v) => _VideoForm(
                    initial: v,
                    videoPicker: videoPicker ?? pickVideoFile,
                    imagePicker: imagePicker,
                    capturePoster: capturePoster ?? captureVideoPoster,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VideoForm extends ConsumerStatefulWidget {
  const _VideoForm({
    required this.initial,
    required this.videoPicker,
    required this.imagePicker,
    required this.capturePoster,
  });

  final HomeVideo initial;
  final ImagePickerFn videoPicker;
  final ImagePickerFn? imagePicker;
  final VideoPosterFn capturePoster;

  @override
  ConsumerState<_VideoForm> createState() => _VideoFormState();
}

class _VideoFormState extends ConsumerState<_VideoForm> {
  late HomeVideo _saved = widget.initial;
  late HomeVideo _video = widget.initial;
  late final _caption = TextEditingController(text: widget.initial.caption);
  VideoUploadStage? _stage;
  bool _saving = false;
  String? _error;

  bool get _busy => _saving || _stage != null;

  bool get _changed =>
      _video.videoPath != _saved.videoPath ||
      _video.posterPath != _saved.posterPath ||
      _caption.text.trim() != _saved.caption;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  void _toast(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _upload() async {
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
      if (!mounted) return;
      setState(() {
        // The built-in caption describes the built-in video only.
        if (_caption.text.trim() == defaultHomeVideoCaption) _caption.clear();
        _video = HomeVideo.uploaded(
          videoPath: up.videoPath,
          posterPath: up.posterPath,
        );
      });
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

  Future<void> _save(HomeVideo next, String done) async {
    if (_busy) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(adminCmsRepositoryProvider).saveHomeVideo(next);
      ref.invalidate(adminHomeVideoProvider);
      refreshPublicHomeVideo(ref);
      if (!mounted) return;
      setState(() {
        _saved = _video = next;
        _caption.text = next.caption;
      });
      _toast(done);
    } on CmsAdminException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Go back to the original video?'),
        content: const Text(
          'The home page will show the video and caption that came with the '
          'website.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('reset-confirm'),
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Use original'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await _save(const HomeVideo.builtIn(), 'Original video restored.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mediaUrl = ref.watch(mediaUrlProvider);

    final preview = SizedBox(
      width: 220,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: AspectRatio(
          aspectRatio: 9 / 16,
          child: SiteVideo(
            url: mediaUrl(_video.videoPath),
            posterUrl: mediaUrl(_video.posterPath),
            semanticLabel: 'Preview of the home page video',
          ),
        ),
      ),
    );

    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FilledButton.icon(
          key: const Key('upload-video'),
          onPressed: _busy ? null : _upload,
          icon: _stage == null
              ? const Icon(Icons.video_call_outlined)
              : const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
          label: Text(switch (_stage) {
            null => 'Upload a new video',
            VideoUploadStage.checking => 'Checking video…',
            VideoUploadStage.cover => 'Making the cover picture…',
            VideoUploadStage.uploading => 'Uploading…',
          }),
        ),
        const SizedBox(height: 8),
        Text(
          'MP4, up to 25 MB. Upright (portrait) video fits best; the sides '
          'of a wide video are cut off, as in the preview.',
          style: theme.textTheme.bodySmall,
        ),
        if (_video.isCustom) ...[
          const SizedBox(height: 20),
          IgnorePointer(
            ignoring: _busy,
            child: AdminImagePicker(
              bucket: MediaBucket.publicMedia,
              folder: _folder,
              label: 'Change cover picture',
              picker: widget.imagePicker,
              onUploaded: (m) => setState(
                () => _video = HomeVideo.uploaded(
                  videoPath: _video.videoPath,
                  posterPath: m.path,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Optional. Shown while the video loads. We take one from the '
            'video for you.',
            style: theme.textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: 24),
        TextField(
          contextMenuBuilder: touchTextMenu,
          key: const Key('video-caption'),
          controller: _caption,
          enabled: !_busy,
          maxLength: maxHomeVideoCaption,
          maxLines: 2,
          minLines: 1,
          decoration: const InputDecoration(
            labelText: 'Caption under the video (optional)',
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _error!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        if (_changed && !_busy)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Not on the website yet. Press Save to publish.'),
          ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton(
              key: const Key('save-video'),
              onPressed: _busy || !_changed
                  ? null
                  : () => _save(
                      _video.withCaption(_caption.text.trim()),
                      'Home page video saved.',
                    ),
              child: Text(_saving ? 'Saving…' : 'Save'),
            ),
            if (_saved.isCustom)
              TextButton(
                key: const Key('reset-video'),
                onPressed: _busy ? null : _reset,
                child: const Text('Use the original video'),
              ),
          ],
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, box) => box.maxWidth < 560
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: preview),
                const SizedBox(height: 24),
                controls,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                preview,
                const SizedBox(width: 32),
                Expanded(child: controls),
              ],
            ),
    );
  }
}
