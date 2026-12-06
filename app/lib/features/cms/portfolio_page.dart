import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/media/media_url.dart';
import '../../core/responsive.dart';
import '../../shared/app_network_image.dart';
import '../../shared/state_views.dart';
import 'cms_models.dart';
import 'cms_repository.dart';
import 'transformations_section.dart';
import '../../shared/sample_label.dart';

/// Portfolio grid with style filter chips; tapping a project opens a detail dialog.
class PortfolioPage extends ConsumerStatefulWidget {
  const PortfolioPage({super.key});

  @override
  ConsumerState<PortfolioPage> createState() => _PortfolioPageState();
}

class _PortfolioPageState extends ConsumerState<PortfolioPage> {
  PortfolioStyle? _style;

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(portfolioProvider(_style));
    // Only offer filters for styles that have projects (falls back to every
    // style while loading or if the full list cannot be read).
    final all = ref.watch(portfolioProvider(null)).value;
    final styles = all == null
        ? PortfolioStyle.values
        : [
            for (final s in PortfolioStyle.values)
              if (all.any((p) => p.style == s) || s == _style) s,
          ];
    return Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        child: ResponsiveContainer(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Our work',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: _style == null,
                      onSelected: (_) => setState(() => _style = null),
                    ),
                    for (final s in styles)
                      ChoiceChip(
                        label: Text(s.label),
                        selected: _style == s,
                        onSelected: (_) => setState(() => _style = s),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                projects.when(
                  loading: () =>
                      const SizedBox(height: 240, child: LoadingView()),
                  error: (_, _) => SizedBox(
                    height: 240,
                    child: ErrorView(
                      message: 'Could not load projects.',
                      onRetry: () => ref.invalidate(portfolioProvider(_style)),
                    ),
                  ),
                  data: (list) => list.isEmpty
                      ? const SizedBox(
                          height: 240,
                          child: EmptyView(
                            message: 'No projects to show here yet.',
                            icon: Icons.photo_library_outlined,
                          ),
                        )
                      : _Grid(list),
                ),
                const SizedBox(height: 40),
                const TransformationsSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Grid extends ConsumerWidget {
  const _Grid(this.projects);
  final List<PortfolioProject> projects;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final columns = context.responsive(mobile: 1, tablet: 2, desktop: 3);
    final mediaUrl = ref.watch(mediaUrlProvider);
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 16.0;
        final width = (c.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final p in projects)
              SizedBox(
                width: width,
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: Key('project-${p.id}'),
                    onTap: () => showProjectDetail(
                      context,
                      p,
                      p.imagePath == null ? null : mediaUrl(p.imagePath!),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppNetworkImage(
                          url: p.imagePath == null
                              ? null
                              : mediaUrl(p.imagePath!),
                          aspectRatio: 4 / 3,
                          semanticLabel: p.title,
                        ),
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (p.isSample) ...[
                                const SampleLabel(text: 'Sample project'),
                                const SizedBox(height: 4),
                              ],
                              Text(
                                p.title,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                p.style.label,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

Future<void> showProjectDetail(
  BuildContext context,
  PortfolioProject p,
  String? imageUrl,
) {
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppNetworkImage(
                url: imageUrl,
                aspectRatio: 4 / 3,
                semanticLabel: p.title,
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (p.isSample) ...[
                      const SampleLabel(text: 'Sample project details'),
                      const SizedBox(height: 6),
                    ],
                    Text(
                      p.title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        p.style.label,
                        if ((p.tankSize ?? '').isNotEmpty) p.tankSize!,
                      ].join(' · '),
                    ),
                    if ((p.description ?? '').isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(p.description!),
                    ],
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Close'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
