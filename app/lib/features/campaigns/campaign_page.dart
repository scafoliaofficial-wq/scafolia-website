import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/media/media_url.dart';
import '../../core/responsive.dart';
import '../../core/seo/page_meta.dart';
import '../../core/text/site_text.dart';
import '../../shared/app_network_image.dart';
import '../../shared/motion.dart';
import '../../shared/smooth_scroll.dart';
import '../../shared/state_views.dart';
import '../cms/cms_repository.dart' show transformationsProvider;
import '../cms/transformations_section.dart';
import '../home/hero_backdrop.dart' show HeroShade;
import '../site/page_layout.dart';
import '../site/site_footer.dart';
import '../theme/build_theme.dart';
import 'campaign.dart';
import 'campaign_form.dart';
import 'campaign_providers.dart';

/// `/offers/<slug>`: the page of one running campaign.
class CampaignPage extends ConsumerWidget {
  const CampaignPage({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(campaignsProvider).isLoading;
    final campaign = ref
        .watch(liveCampaignsProvider)
        .where((c) => c.slug == slug)
        .firstOrNull;
    final Widget body;
    if (campaign != null) {
      body = PageTitle(
        meta: customMeta(campaign.title, description: campaign.body),
        child: _CampaignBody(campaign),
      );
    } else if (loading) {
      body = const LoadingView();
    } else {
      // Ended, or never existed: nothing for search engines to keep.
      body = PageTitle(
        meta: customMeta(tx('seo.offer.title'), noindex: true),
        child: EmptyView(
          message: tx('campaign.over'),
          icon: Icons.event_busy_outlined,
          action: FilledButton(
            onPressed: () => context.go('/'),
            child: Text(tx('campaign.over_button')),
          ),
        ),
      );
    }
    return Material(type: MaterialType.transparency, child: body);
  }
}

class _CampaignBody extends ConsumerStatefulWidget {
  const _CampaignBody(this.campaign);
  final Campaign campaign;

  @override
  ConsumerState<_CampaignBody> createState() => _CampaignBodyState();
}

class _CampaignBodyState extends ConsumerState<_CampaignBody> {
  final _optionsKey = GlobalKey();
  final _formKey = GlobalKey();

  /// The chosen option's position, or null for "not sure yet".
  int? _option;

  void _scrollTo(GlobalKey key) {
    final target = key.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: reduceMotion(context) ? Duration.zero : Motion.medium,
      curve: Motion.settle,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.campaign;
    final scheme = Theme.of(context).colorScheme;
    final booking = c.design == CampaignDesign.booking;
    final pairs = ref.watch(transformationsProvider).value ?? const [];

    final sections = booking
        ? [
            _BookingHero(c),
            if (c.points.isNotEmpty)
              _Section(child: _Points(c, title: tx('campaign.checks'))),
            const ClosingCta(),
          ]
        : [
            _OfferHero(
              c,
              onAsk: () => _scrollTo(_formKey),
              onOptions: c.options.isEmpty
                  ? null
                  : () => _scrollTo(_optionsKey),
            ),
            if (c.points.isNotEmpty)
              _Section(child: _Points(c, title: tx('campaign.included'))),
            if (pairs.isNotEmpty)
              _Section(top: false, child: const TransformationsSection()),
            if (c.options.isNotEmpty)
              _Section(
                key: _optionsKey,
                top: false,
                child: _Options(
                  c.options,
                  selected: _option,
                  onSelect: (i) => setState(() => _option = i),
                ),
              ),
            _Section(
              key: _formKey,
              color: scheme.surfaceContainerLow,
              child: _FormSection(
                c,
                option: _option,
                onOption: (i) => setState(() => _option = i),
              ),
            ),
          ];

    return InViewScope(
      child: SmoothScroll(
        builder: (context, controller) => SingleChildScrollView(
          controller: controller,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final s in sections) RepaintBoundary(child: s),
              const RepaintBoundary(child: SiteFooter()),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({super.key, required this.child, this.color, this.top = true});
  final Widget child;
  final Color? color;
  final bool top;

  @override
  Widget build(BuildContext context) {
    final pad = context.responsive(mobile: 64.0, tablet: 80.0, desktop: 96.0);
    return ColoredBox(
      color: color ?? Colors.transparent,
      child: Padding(
        padding: EdgeInsets.only(top: top ? pad : 0, bottom: pad),
        child: ResponsiveContainer(child: child),
      ),
    );
  }
}

/// Title, text and offer line over a photo.
class _Intro extends StatelessWidget {
  const _Intro(this.campaign, {this.showOffer = false});
  final Campaign campaign;
  final bool showOffer;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final mobile = context.isMobile;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            campaign.title,
            style: (mobile ? t.displaySmall : t.displayMedium)?.copyWith(
              color: Colors.white,
            ),
          ),
        ),
        if (campaign.body.isNotEmpty) ...[
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Text(
              campaign.body,
              style: t.bodyLarge?.copyWith(
                color: Colors.white.withValues(alpha: 0.88),
                height: 1.6,
              ),
            ),
          ),
        ],
        if (showOffer && campaign.offerLine.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            campaign.offerLine,
            style: t.bodyLarge?.copyWith(
              color: SiteColors.primaryContainer,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Offer page
// ---------------------------------------------------------------------------

class _OfferHero extends ConsumerWidget {
  const _OfferHero(this.campaign, {required this.onAsk, this.onOptions});
  final Campaign campaign;
  final VoidCallback onAsk;
  final VoidCallback? onOptions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mobile = context.isMobile;
    final height = MediaQuery.sizeOf(context).height;
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Intro(campaign),
        const SizedBox(height: 28),
        Wrap(
          spacing: 20,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PrimaryButton(label: campaign.button, onPressed: onAsk),
            if (onOptions != null)
              ArrowLink(
                label: tx('campaign.see_options'),
                color: Colors.white,
                onPressed: onOptions!,
              ),
          ],
        ),
      ],
    );
    final deal = _Deal(campaign);
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: mobile
            ? math.max(520, height * 0.82)
            : (height * 0.86).clamp(560, 860),
      ),
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned.fill(
            child: AppNetworkImage(
              url: ref.watch(mediaUrlProvider)(campaign.imagePath),
              placeholderColor: SiteColors.background,
            ),
          ),
          Positioned.fill(child: HeroShade(phone: mobile)),
          ResponsiveContainer(
            child: Padding(
              padding: EdgeInsets.only(top: 96, bottom: mobile ? 32 : 72),
              child: mobile
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [words, const SizedBox(height: 32), deal],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(flex: 3, child: words),
                        const SizedBox(width: 48),
                        Expanded(flex: 2, child: deal),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The offer in large type, its last day and the time left.
class _Deal extends ConsumerStatefulWidget {
  const _Deal(this.campaign);
  final Campaign campaign;

  @override
  ConsumerState<_Deal> createState() => _DealState();
}

class _DealState extends ConsumerState<_Deal> {
  late final Timer _tick = Timer.periodic(
    const Duration(seconds: 20),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _tick; // starts it
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = widget.campaign;
    final left = c.endsAt.difference(ref.watch(campaignClockProvider)());
    const figures = [FontFeature.liningFigures()];

    Widget part(int n, String label) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$n',
          style: t.headlineLarge?.copyWith(
            color: Colors.white,
            fontFeatures: figures,
          ),
        ),
        Text(label, style: t.bodySmall?.copyWith(color: Colors.white)),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 16),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: SiteColors.primary)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (c.tagLabel.isNotEmpty)
            Text(
              c.tagLabel,
              style: t.displayLarge?.copyWith(
                color: SiteColors.primaryContainer,
                fontFeatures: figures,
              ),
            ),
          const SizedBox(height: 6),
          Text(
            tx('campaign.ends', {
              'date': DateFormat('d MMMM').format(c.endsOn),
            }),
            style: t.bodyLarge?.copyWith(color: Colors.white),
          ),
          if (!left.isNegative) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 24,
              runSpacing: 8,
              children: [
                part(left.inDays, tx('campaign.days')),
                part(left.inHours % 24, tx('campaign.hours')),
                part(left.inMinutes % 60, tx('campaign.minutes')),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Points extends StatelessWidget {
  const _Points(this.campaign, {required this.title});
  final Campaign campaign;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = theme.textTheme;
    Widget point(CampaignPoint p) => Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.check, size: 20, color: SiteColors.accent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.title, style: t.titleMedium),
                if (p.text.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(p.text, style: t.bodyMedium?.copyWith(height: 1.5)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeading(title: title),
        EqualHeightGrid(
          columns: context.responsive(mobile: 1, tablet: 2, desktop: 2),
          gap: context.responsive(mobile: 0, tablet: 24, desktop: 32),
          children: [for (final p in campaign.points) point(p)],
        ),
      ],
    );
  }
}

class _Options extends StatelessWidget {
  const _Options(
    this.options, {
    required this.selected,
    required this.onSelect,
  });
  final List<CampaignOption> options;
  final int? selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = theme.textTheme;
    final scheme = theme.colorScheme;

    Widget card(int i) {
      final o = options[i];
      final on = i == selected;
      final now = o.offerPrice ?? o.price;
      return Semantics(
        selected: on,
        child: Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: on ? scheme.primary : scheme.outlineVariant,
              width: on ? 2 : 1,
            ),
          ),
          child: InkWell(
            key: Key('campaign-option-$i'),
            onTap: () => onSelect(i),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(o.name, style: t.headlineSmall),
                  if (o.note.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(o.note, style: t.bodyMedium?.copyWith(height: 1.5)),
                  ],
                  if (now != null) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          priceLabel(now, from: true),
                          style: t.titleMedium?.copyWith(color: scheme.primary),
                        ),
                        if (o.offerPrice != null && o.price != null)
                          Text(
                            formatInr(o.price!),
                            semanticsLabel: tx('campaign.usual_price', {
                              'price': formatInr(o.price!),
                            }),
                            style: t.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Icon(
                        on
                            ? Icons.check_circle_outline
                            : Icons.radio_button_unchecked,
                        size: 18,
                        color: on ? scheme.primary : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          on
                              ? tx('campaign.option_selected')
                              : tx('campaign.option_select'),
                          style: t.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeading(
          title: tx('campaign.options'),
          intro: txOrNull('campaign.options_intro'),
        ),
        EqualHeightGrid(
          columns: context.responsive(
            mobile: 1,
            tablet: 2,
            desktop: math.min(3, options.length),
          ),
          children: [for (var i = 0; i < options.length; i++) card(i)],
        ),
      ],
    );
  }
}

class _FormSection extends StatelessWidget {
  const _FormSection(this.campaign, {this.option, required this.onOption});
  final Campaign campaign;
  final int? option;
  final ValueChanged<int?> onOption;

  @override
  Widget build(BuildContext context) {
    final heading = SectionHeading(
      title: tx('campaign.form_title'),
      intro: txOrNull('campaign.form_text'),
    );
    final form = CampaignForm(
      campaign: campaign,
      option: option,
      onOption: onOption,
    );
    return context.isMobile
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [heading, form],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: heading),
              const SizedBox(width: 48),
              Expanded(child: form),
            ],
          );
  }
}

// ---------------------------------------------------------------------------
// Booking page
// ---------------------------------------------------------------------------

class _BookingHero extends ConsumerWidget {
  const _BookingHero(this.campaign);
  final Campaign campaign;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final stacked = !context.isDesktop;
    final intro = _Intro(campaign, showOffer: true);
    final panel = Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: EdgeInsets.all(context.isMobile ? 16 : 28),
        child: CampaignForm(campaign: campaign),
      ),
    );
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: AppNetworkImage(
            url: ref.watch(mediaUrlProvider)(campaign.imagePath),
            placeholderColor: SiteColors.background,
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.6, 1],
                colors: [
                  Color(0xB0010206),
                  Color(0xC9010206),
                  SiteColors.background,
                ],
              ),
            ),
          ),
        ),
        ResponsiveContainer(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 56),
            child: stacked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [intro, const SizedBox(height: 32), panel],
                  )
                : Row(
                    children: [
                      Expanded(child: intro),
                      const SizedBox(width: 64),
                      SizedBox(width: 480, child: panel),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}
