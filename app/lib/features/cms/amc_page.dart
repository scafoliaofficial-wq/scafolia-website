import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/responsive.dart';
import '../../shared/state_views.dart';
import '../leads/inquiry_models.dart';
import '../site/page_layout.dart';
import 'cms_models.dart';
import 'cms_repository.dart';
import '../../shared/sample_label.dart';

/// `/contact` link that prefills the form for [tier]: service = Maintenance/AMC
/// and a starter message naming the plan.
String amcEnquiryPath(AmcTier tier) => Uri(
  path: '/contact',
  queryParameters: {
    'service': ServiceCategory.maintenanceAmc.dbValue,
    'message': "Hi, I'd like to know more about the ${tier.name} AMC plan.",
  },
).toString();

/// Annual Maintenance Contract plans as cards, each with an "Enquire" button.
class AmcPage extends ConsumerWidget {
  const AmcPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tiers = ref.watch(amcTiersProvider);
    return Material(
      type: MaterialType.transparency,
      child: tiers.when(
        loading: () => const LoadingView(),
        error: (_, _) => ErrorView(
          message: 'Could not load our plans.',
          onRetry: () => ref.invalidate(amcTiersProvider),
        ),
        data: (list) => list.isEmpty
            ? EmptyView(
                message: 'Our maintenance plans are coming soon. Contact us to learn more.',
                icon: Icons.build_outlined,
                action: FilledButton(
                  onPressed: () => context.go('/contact'),
                  child: const Text('Contact us'),
                ),
              )
            : _Plans(list),
      ),
    );
  }
}

class _Plans extends StatelessWidget {
  const _Plans(this.tiers);
  final List<AmcTier> tiers;

  @override
  Widget build(BuildContext context) {
    final columns = context.responsive(mobile: 1, tablet: 2, desktop: 3);
    return PublicPage(
      callToAction: true,
      header: const PageHeader(
        eyebrow: 'Care plans',
        title: 'Maintenance plans',
        intro:
            'Keep your aquarium healthy all year with a regular service plan.',
      ),
      child: EqualHeightGrid(
        columns: columns,
        children: [for (final t in tiers) _TierCard(t)],
      ),
    );
  }
}

class _TierCard extends StatelessWidget {
  const _TierCard(this.tier);
  final AmcTier tier;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (tier.isSample) ...[
              const SampleLabel(text: 'Sample plan and price'),
              const SizedBox(height: 6),
            ],
            Text(tier.name, style: theme.textTheme.headlineMedium),
            if ((tier.priceText ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                tier.priceText!,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 12),
            for (final f in tier.features)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.check,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(f)),
                  ],
                ),
              ),
            const Spacer(),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: Key('enquire-${tier.id}'),
                onPressed: () => context.go(amcEnquiryPath(tier)),
                child: const Text('Enquire'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
