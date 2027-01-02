import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/media/media_url.dart';
import '../../core/responsive.dart';
import '../../core/text/site_text.dart';
import '../../shared/app_network_image.dart';
import '../site/page_layout.dart' show PrimaryButton;
import '../theme/build_theme.dart';
import 'campaign_providers.dart';

/// Gold line above the menu of the home page. Nothing when no campaign uses it.
class CampaignStrip extends ConsumerWidget {
  const CampaignStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(stripCampaignProvider);
    if (c == null) return const SizedBox.shrink();
    final style = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: SiteColors.onPrimary, fontWeight: FontWeight.w500);
    return Material(
      color: SiteColors.primary,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              key: const Key('campaign-strip'),
              onTap: () => context.go(c.path),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                child: Text.rich(
                  TextSpan(
                    text: c.offerLine.isEmpty ? c.title : c.offerLine,
                    children: [
                      const TextSpan(text: '  '),
                      TextSpan(
                        text: c.button,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ],
                  ),
                  style: style,
                ),
              ),
            ),
          ),
          IconButton(
            key: const Key('campaign-strip-close'),
            tooltip: tx('campaign.close'),
            color: SiteColors.onPrimary,
            icon: const Icon(Icons.close, size: 20),
            onPressed: () => ref
                .read(campaignMemoryProvider.notifier)
                .close(c, CampaignSpot.strip),
          ),
        ],
      ),
    );
  }
}

/// Photo and text side by side, further down the home page.
class CampaignBand extends ConsumerWidget {
  const CampaignBand({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(bandCampaignProvider);
    if (c == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final t = theme.textTheme;
    final mobile = context.isMobile;

    final photo = AppNetworkImage(
      url: ref.watch(mediaUrlProvider)(c.imagePath),
      placeholderColor: SiteColors.background,
    );
    final words = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: mobile ? 16 : 48,
        vertical: mobile ? 40 : 64,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(c.title, style: mobile ? t.headlineLarge : t.displaySmall),
          if (c.body.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(c.body, style: t.bodyLarge?.copyWith(height: 1.6)),
          ],
          if (c.offerLine.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              c.offerLine,
              style: t.bodyLarge?.copyWith(
                color: SiteColors.primaryContainer,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          const SizedBox(height: 28),
          PrimaryButton(label: c.button, onPressed: () => context.go(c.path)),
        ],
      ),
    );

    return DecoratedBox(
      key: const Key('campaign-band'),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        border: Border.symmetric(
          horizontal: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: mobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(aspectRatio: 16 / 10, child: photo),
                words,
              ],
            )
          : ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 440),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Row(
                      children: [
                        Expanded(child: SizedBox.expand(child: photo)),
                        const Expanded(child: SizedBox()),
                      ],
                    ),
                  ),
                  // The words set the height; the photo fills it.
                  Row(
                    children: [
                      const Expanded(child: SizedBox(height: 440)),
                      Expanded(child: words),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}
