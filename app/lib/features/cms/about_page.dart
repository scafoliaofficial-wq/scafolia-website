import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/media/media_url.dart';
import '../../core/responsive.dart';
import '../../core/site_info.dart';
import '../../shared/app_network_image.dart';
import '../../shared/state_views.dart';
import '../../shared/url_opener.dart';
import 'cms_models.dart';
import 'cms_repository.dart';
import '../site/page_layout.dart';
import '../../shared/sample_label.dart';

/// About / Founder page: bio, credentials, milestone counters and press.
/// Each section loads on its own; one that fails or is empty is simply hidden.
class AboutPage extends ConsumerWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final founder = ref.watch(founderProvider);
    final milestones = ref.watch(milestonesProvider);
    final press = ref.watch(pressProvider);

    final loading =
        founder.isLoading || milestones.isLoading || press.isLoading;
    final f = founder.value;
    final m = milestones.value ?? const <Milestone>[];
    final p = press.value ?? const <PressHighlight>[];

    Widget body;
    if (loading) {
      body = const LoadingView();
    } else if (f == null && m.isEmpty && p.isEmpty) {
      body = founder.hasError && milestones.hasError && press.hasError
          ? ErrorView(
              message: 'Could not load this page.',
              onRetry: () {
                ref.invalidate(founderProvider);
                ref.invalidate(milestonesProvider);
                ref.invalidate(pressProvider);
              },
            )
          : const EmptyView(
              message: 'Our story is coming soon.',
              icon: Icons.info_outline,
            );
    } else {
      body = PublicPage(
        callToAction: true,
        header: const PageHeader(
          eyebrow: 'About us',
          title: 'Nature, design, harmony.',
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (f != null) _FounderSection(f),
            if (m.isNotEmpty) ...[const SizedBox(height: 64), _Milestones(m)],
            if (p.isNotEmpty) ...[const SizedBox(height: 64), _Press(p)],
          ],
        ),
      );
    }
    return Material(type: MaterialType.transparency, child: body);
  }
}

class _FounderSection extends ConsumerWidget {
  const _FounderSection(this.founder);
  final FounderProfile founder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final path = founder.photoPath ?? '';
    // Until a founder photo is uploaded, one of our own planted tanks.
    final photo = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: path.isEmpty
          ? AppNetworkImage(
              url: siteAssetUrl(SiteInfo.plantsPhoto),
              aspectRatio: 4 / 5,
              semanticLabel: 'Red stem plants and moss in a planted aquarium',
            )
          : AppNetworkImage(
              url: ref.watch(mediaUrlProvider)(path),
              aspectRatio: 1,
              semanticLabel: founder.name.isEmpty ? 'Founder' : founder.name,
            ),
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (founder.name.isNotEmpty)
          Text(founder.name, style: theme.textTheme.displaySmall),
        if ((founder.headline ?? '').isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            founder.headline!,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ],
        if ((founder.bio ?? '').isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            founder.bio!,
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.7),
          ),
        ],
        if ((founder.credentials ?? '').isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Credentials', style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(founder.credentials!),
        ],
      ],
    );
    return context.isMobile
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [photo, const SizedBox(height: 28), text],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 4, child: photo),
              const SizedBox(width: 56),
              Expanded(flex: 7, child: text),
            ],
          );
  }
}

class _Milestones extends StatelessWidget {
  const _Milestones(this.items);
  final List<Milestone> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fmt = NumberFormat.decimalPattern('en_IN');
    return Wrap(
      key: const Key('milestones'),
      spacing: 16,
      runSpacing: 16,
      alignment: WrapAlignment.center,
      children: [
        for (final m in items)
          SizedBox(
            width: 160,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 20,
                  horizontal: 12,
                ),
                child: Column(
                  children: [
                    Text(
                      '${fmt.format(m.value)}${m.suffix}',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(m.label, textAlign: TextAlign.center),
                    if (m.isSample) ...[
                      const SizedBox(height: 6),
                      const SampleLabel(text: 'Sample figure'),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Press extends ConsumerWidget {
  const _Press(this.items);
  final List<PressHighlight> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('In the press', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        for (final p in items)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(p.title),
            subtitle: Text(
              [
                if ((p.source ?? '').isNotEmpty) p.source!,
                if (p.publishedOn != null)
                  DateFormat.yMMM().format(p.publishedOn!),
              ].join(' · '),
            ),
            trailing: (p.url ?? '').isEmpty
                ? null
                : const Icon(Icons.open_in_new),
            onTap: (p.url ?? '').isEmpty
                ? null
                : () async {
                    final uri = Uri.tryParse(p.url!);
                    if (uri == null ||
                        !(uri.scheme == 'http' || uri.scheme == 'https')) {
                      return;
                    }
                    await ref.read(urlOpenerProvider)(uri);
                  },
          ),
      ],
    );
  }
}
