import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/media/file_picker.dart';
import '../../../core/media/media_repository.dart';
import '../../../core/media/video_poster.dart';
import '../../../core/media/video_upload.dart';
import '../../../core/text/site_text.dart';
import '../../../shared/admin_image_picker.dart';
import '../../../shared/state_views.dart';
import '../../cms/home_hero.dart';
import '../../home/hero_backdrop.dart';
import '../../theme/build_theme.dart' show displayFontFamily;
import 'admin_cms_repository.dart';

/// Folder in `public-media`; the database only accepts paths inside it.
const _folder = 'hero';

/// `/admin/cms/hero`: the photo or video behind the headline at the top of the
/// home page. Uploads are previewed here and go live only on Save.
class HeroAdminPage extends ConsumerWidget {
  const HeroAdminPage({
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
    final hero = ref.watch(adminHomeHeroProvider);
    return Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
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
                        'Home page top section',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'The photo or video behind the headline. Videos play '
                  'silently and repeat. To change the headline and buttons, '
                  'use Website text.',
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.edit_note),
                    label: const Text('Edit the words'),
                    onPressed: () => context.go('/admin/cms/text'),
                  ),
                ),
                const SizedBox(height: 16),
                // No form until the current settings are known, so a failed
                // load can never be saved over them.
                hero.when(
                  loading: () =>
                      const SizedBox(height: 200, child: LoadingView()),
                  error: (_, _) => SizedBox(
                    height: 240,
                    child: ErrorView(
                      message: 'Could not load the top section.',
                      onRetry: () => ref.invalidate(adminHomeHeroProvider),
                    ),
                  ),
                  data: (h) => _HeroForm(
                    initial: h,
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

class _HeroForm extends ConsumerStatefulWidget {
  const _HeroForm({
    required this.initial,
    required this.videoPicker,
    required this.imagePicker,
    required this.capturePoster,
  });

  final HomeHero initial;
  final ImagePickerFn videoPicker;
  final ImagePickerFn? imagePicker;
  final VideoPosterFn capturePoster;

  @override
  ConsumerState<_HeroForm> createState() => _HeroFormState();
}

class _HeroFormState extends ConsumerState<_HeroForm> {
  late HomeHero _saved = widget.initial;
  late HomeHero _hero = widget.initial;

  /// The video upload in progress, and which screen it is for.
  ({bool phone, VideoUploadStage stage})? _uploading;
  bool _saving = false;
  String? _videoError;
  bool _videoErrorPhone = false;
  String? _saveError;

  bool get _busy => _saving || _uploading != null;

  void _set(bool phone, HeroMedia? media) => setState(() {
    _saveError = null;
    _hero = phone
        ? HomeHero(wide: _hero.wide, tall: media)
        : HomeHero(wide: media, tall: _hero.tall);
  });

  Future<void> _uploadVideo(bool phone) async {
    setState(() => _videoError = null);
    void fail(String message) {
      if (!mounted) return;
      setState(() {
        _videoError = message;
        _videoErrorPhone = phone;
      });
    }

    try {
      final file = await widget.videoPicker();
      if (file == null || !mounted) return; // cancelled
      final up = await uploadVideo(
        file,
        repository: ref.read(mediaRepositoryProvider),
        folder: _folder,
        capturePoster: widget.capturePoster,
        onStage: (s) {
          if (mounted) setState(() => _uploading = (phone: phone, stage: s));
        },
      );
      if (mounted) {
        _set(phone, HeroMedia(image: up.posterPath, video: up.videoPath));
      }
    } on VideoValidationException catch (e) {
      fail(e.message);
    } catch (_) {
      fail('Upload failed. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _uploading = null);
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    final next = _hero;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await ref.read(adminCmsRepositoryProvider).saveHomeHero(next);
      ref.invalidate(adminHomeHeroProvider);
      refreshPublicHomeHero(ref);
      if (mounted) setState(() => _saved = next);
    } on CmsAdminException catch (e) {
      if (mounted) setState(() => _saveError = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _preview(bool phone) {
    final media = _hero.mediaFor(phone: phone);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: AspectRatio(
        aspectRatio: phone ? 390 / 692 : 16 / 7.5,
        child: LayoutBuilder(
          builder: (context, box) => Stack(
            fit: StackFit.expand,
            children: [
              HeroMediaView(
                key: ValueKey((media.image, media.video)),
                media: media,
                phone: phone,
              ),
              HeroShade(phone: phone),
              Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    0,
                    16,
                    phone ? 72 : (box.maxWidth * 0.1).clamp(16.0, 48.0),
                  ),
                  child: Text(
                    tx('home.hero.title'),
                    style: TextStyle(
                      fontFamily: displayFontFamily,
                      fontWeight: FontWeight.w600,
                      // Shrinks with the preview, so it is never cut off.
                      fontSize: phone
                          ? 22
                          : (box.maxWidth * 0.07).clamp(14.0, 28.0),
                      height: 1.05,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _slot(bool phone) {
    final theme = Theme.of(context);
    final id = phone ? 'phone' : 'computer';
    final own = phone ? _hero.tall : _hero.wide;
    final stage = _uploading?.phone == phone ? _uploading!.stage : null;

    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          own != null
              ? (own.isVideo ? 'Showing your video' : 'Showing your photo')
              : phone && _hero.wide != null
              ? 'Showing the same as computers'
              : 'Showing the original photo',
          key: Key('hero-state-$id'),
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 12),
        IgnorePointer(
          ignoring: _busy,
          child: AdminImagePicker(
            key: Key('hero-photo-$id'),
            bucket: MediaBucket.publicMedia,
            folder: _folder,
            label: 'Upload a photo',
            picker: widget.imagePicker,
            onUploaded: (m) => _set(phone, HeroMedia(image: m.path)),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: Key('hero-video-$id'),
          onPressed: _busy ? null : () => _uploadVideo(phone),
          icon: stage == null
              ? const Icon(Icons.video_call_outlined)
              : const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
          label: Text(switch (stage) {
            null => 'Upload a video',
            VideoUploadStage.checking => 'Checking video…',
            VideoUploadStage.cover => 'Making the cover picture…',
            VideoUploadStage.uploading => 'Uploading…',
          }),
        ),
        if (own != null) ...[
          const SizedBox(height: 8),
          TextButton(
            key: Key('hero-clear-$id'),
            onPressed: _busy ? null : () => _set(phone, null),
            child: Text(
              phone && _hero.wide != null
                  ? 'Use the same as computers'
                  : 'Use the original photo',
            ),
          ),
        ],
        if (_videoError != null && _videoErrorPhone == phone)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _videoError!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        const SizedBox(height: 12),
        Text(
          '${phone ? 'Upright (portrait)' : 'Wide (landscape)'} works best. '
          'Photos: JPG, PNG or WebP. Videos: MP4, up to 25 MB; a short clip '
          'of 10 to 20 seconds loads fastest.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              phone ? 'On phones' : 'On computers and tablets',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, box) {
                final preview = _preview(phone);
                if (box.maxWidth < 600) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      phone ? SizedBox(width: 200, child: preview) : preview,
                      const SizedBox(height: 16),
                      controls,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: phone ? 200 : box.maxWidth * 0.6,
                      child: preview,
                    ),
                    const SizedBox(width: 24),
                    Expanded(child: controls),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final changed = _hero != _saved;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _slot(false),
        _slot(true),
        if (_saveError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _saveError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton(
              key: const Key('save-hero'),
              onPressed: _busy || !changed ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Save'),
            ),
            if (changed && !_busy)
              TextButton(
                key: const Key('discard-hero'),
                onPressed: () => setState(() => _hero = _saved),
                child: const Text('Discard changes'),
              ),
            Text(
              changed
                  ? 'Not on the website yet. Press Save to publish.'
                  : 'This is what the website shows now.',
            ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
