import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/responsive.dart';
import '../../core/site_info.dart';
import '../../shared/url_opener.dart';
import '../site/page_layout.dart';
import '../cms/cms_repository.dart';
import '../../shared/state_views.dart';
import 'gallery_models.dart';
import 'gallery_viewer.dart';
import '../../core/text/site_text.dart';

/// Photos and videos from ScaFolia's Instagram, filtered by subject.
class GalleryPage extends ConsumerStatefulWidget {
  const GalleryPage({super.key});

  @override
  ConsumerState<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends ConsumerState<GalleryPage> {
  /// Added at a time, so the page stays light to scroll.
  static const _step = 24;

  GalleryGroup? _group;
  bool _videos = false;
  int _shown = _step;

  void _filter({GalleryGroup? group, bool videos = false}) => setState(() {
    _group = group;
    _videos = videos;
    _shown = _step;
  });

  @override
  Widget build(BuildContext context) {
    final gallery = ref.watch(galleryProvider).value;
    final items = [
      for (final g in gallery ?? const <GalleryItem>[])
        if (_videos ? g.isVideo : _group == null || g.group == _group) g,
    ];
    final visible = items.take(_shown).toList();
    final columns = galleryColumns(
      visible,
      context.responsive(mobile: 2, tablet: 3, desktop: 4),
    );
    final gap = context.isMobile ? 10.0 : 16.0;

    return Material(
      type: MaterialType.transparency,
      child: PublicPage(
        callToAction: true,
        header: PageHeader(
          eyebrow: tx('gallery.eyebrow'),
          title: tx('gallery.title'),
          intro: txOrNull('gallery.intro'),
          image: 'brand/gallery/dutch-colour-bed.webp',
          alignment: Alignment(0, 0.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: Text(tx('gallery.all')),
                  selected: _group == null && !_videos,
                  onSelected: (_) => _filter(),
                ),
                for (final g in GalleryGroup.values)
                  ChoiceChip(
                    label: Text(g.label),
                    selected: _group == g,
                    onSelected: (_) => _filter(group: g),
                  ),
                ChoiceChip(
                  label: Text(tx('gallery.videos')),
                  selected: _videos,
                  onSelected: (_) => _filter(videos: true),
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (gallery == null)
              const SizedBox(height: 240, child: LoadingView())
            else if (items.isEmpty)
              Text(tx('gallery.empty')),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var c = 0; c < columns.length; c++) ...[
                  if (c > 0) SizedBox(width: gap),
                  Expanded(
                    child: Column(
                      children: [
                        for (final i in columns[c])
                          Padding(
                            key: ValueKey(items[i].name),
                            padding: EdgeInsets.only(bottom: gap),
                            child: GalleryTile(items: items, index: i),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 24),
            Center(
              child: Wrap(
                spacing: 16,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  if (items.length > _shown)
                    PrimaryButton(
                      label: tx('gallery.more'),
                      onPressed: () => setState(() => _shown += _step),
                    ),
                  OutlinedButton(
                    onPressed: () => ref.read(urlOpenerProvider)(
                      Uri.parse(SiteInfo.instagramUrl),
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 52),
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                    ),
                    child: Text(tx('gallery.instagram')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
