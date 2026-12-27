import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/media/media_url.dart';
import '../../core/responsive.dart';
import '../../shared/app_network_image.dart';
import 'before_after_slider.dart';
import 'cms_repository.dart';
import '../../shared/sample_label.dart';
import '../../core/text/site_text.dart';

/// "Transformations" block: one before/after slider per published row.
/// Shows nothing while loading, when empty, or if loading fails.
class TransformationsSection extends ConsumerWidget {
  const TransformationsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(transformationsProvider).value ?? const [];
    if (items.isEmpty) return const SizedBox.shrink();
    final mediaUrl = ref.watch(mediaUrlProvider);
    // One pair on its own fills the row as a wide picture.
    final single = items.length == 1 && !context.isMobile;
    final columns = single
        ? 1
        : context.responsive(mobile: 1, tablet: 2, desktop: 2);
    final theme = Theme.of(context);

    return Column(
      key: const Key('transformations'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tx('transformations.title'), style: theme.textTheme.headlineLarge),
        const SizedBox(height: 8),
        Text(tx('transformations.intro')),
        const SizedBox(height: 24),
        LayoutBuilder(
          builder: (context, c) {
            const gap = 16.0;
            final width = (c.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: 24,
              children: [
                for (final t in items)
                  SizedBox(
                    width: width,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: BeforeAfterSlider(
                            aspectRatio: single ? 2 : 4 / 3,
                            before: AppNetworkImage(
                              url: mediaUrl(t.beforePath),
                              semanticLabel: tx('transformations.before'),
                            ),
                            after: AppNetworkImage(
                              url: mediaUrl(t.afterPath),
                              semanticLabel: tx('transformations.after'),
                            ),
                          ),
                        ),
                        if ((t.caption ?? '').isNotEmpty || t.isSample) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (t.isSample)
                                SampleLabel(text: tx('sample.images')),
                              if ((t.caption ?? '').isNotEmpty)
                                Text(t.caption!),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
