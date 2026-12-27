import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/media/media_url.dart';
import '../../core/responsive.dart';
import '../../core/site_info.dart';
import '../../shared/app_network_image.dart';
import '../../shared/motion.dart';
import '../../shared/url_opener.dart';
import '../leads/inquiry_models.dart';
import '../theme/build_theme.dart';
import '../whatsapp/open_chat.dart';
import 'page_layout.dart';
import '../../core/text/site_text.dart';

String get primaryCtaLabel => tx('cta.primary');
String get planGreeting => tx('whatsapp.plan_greeting');

/// `/contact` link with the service (and a message) already filled in.
String contactPath(ServiceCategory s, [String? message]) => Uri(
  path: '/contact',
  queryParameters: {'service': s.dbValue, 'message': ?message},
).toString();

/// Closing invitation over a tank photo, above the footer.
class ClosingCta extends ConsumerWidget {
  const ClosingCta({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final mobile = context.isMobile;
    return Stack(
      children: [
        // One pixel in, so no line of the photo shows at the joins.
        Positioned.fill(
          top: 1,
          bottom: 1,
          child: LazyMedia(
            placeholder: const ColoredBox(color: SiteColors.background),
            child: AppNetworkImage(
              url: siteAssetUrl(SiteInfo.plantsPhoto),
              alignment: const Alignment(0, 0.05),
              placeholderColor: SiteColors.background,
            ),
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.3, 0.7, 1],
                colors: [
                  SiteColors.background,
                  Color(0xB3010206),
                  Color(0xB3010206),
                  SiteColors.background,
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(vertical: mobile ? 88 : 136),
          child: ResponsiveContainer(
            child: Column(
              crossAxisAlignment: mobile
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: [
                Text(
                  tx('closing.title'),
                  textAlign: mobile ? TextAlign.start : TextAlign.center,
                  style: (mobile ? t.displaySmall : t.displayMedium)?.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Text(
                    tx('closing.text'),
                    textAlign: mobile ? TextAlign.start : TextAlign.center,
                    style: t.bodyLarge?.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                      height: 1.6,
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                Wrap(
                  spacing: 20,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    PrimaryButton(
                      label: primaryCtaLabel,
                      onPressed: () => context.go(
                        contactPath(ServiceCategory.customAquascapeBuild),
                      ),
                    ),
                    ArrowLink(
                      label: tx('closing.whatsapp'),
                      color: Colors.white,
                      onPressed: () =>
                          openWhatsAppChat(context, ref, planGreeting),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Site footer with links and contact details. Business details live in
/// [SiteInfo].
class SiteFooter extends ConsumerWidget {
  const SiteFooter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    const fg = Colors.white;
    final muted = fg.withValues(alpha: 0.7);

    Widget link(String label, VoidCallback onTap) => HoverFocus(
      builder: (context, active) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: AnimatedDefaultTextStyle(
            duration: Motion.fast,
            style: (t.bodyMedium ?? const TextStyle()).copyWith(
              color: active ? SiteColors.primary : muted,
            ),
            child: Text(label),
          ),
        ),
      ),
    );

    Widget heading(String s) =>
        Padding(padding: const EdgeInsets.only(bottom: 8), child: Eyebrow(s));

    void open(String url) => ref.read(urlOpenerProvider)(Uri.parse(url));

    return ColoredBox(
      color: SiteColors.background,
      child: ResponsiveContainer(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 56),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 64,
                  runSpacing: 40,
                  children: [
                    SizedBox(
                      width: 260,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 200,
                            child: AspectRatio(
                              aspectRatio: 900 / 799,
                              child: LazyMedia(
                                placeholder: const ColoredBox(
                                  color: SiteColors.background,
                                ),
                                child: AppNetworkImage(
                                  url: siteAssetUrl(SiteInfo.logoLockup),
                                  fit: BoxFit.contain,
                                  placeholderColor: SiteColors.background,
                                  semanticLabel: tx('a11y.logo', {
                                    'name': SiteInfo.name,
                                  }),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            SiteInfo.tagline,
                            style: t.bodyMedium?.copyWith(color: muted),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        heading(tx('footer.explore')),
                        link(
                          tx('footer.catalog'),
                          () => context.go('/catalog'),
                        ),
                        link(
                          tx('footer.portfolio'),
                          () => context.go('/portfolio'),
                        ),
                        link(
                          tx('footer.gallery'),
                          () => context.go('/gallery'),
                        ),
                        link(tx('footer.amc'), () => context.go('/amc')),
                        link(tx('footer.about'), () => context.go('/about')),
                        link(
                          tx('footer.reviews'),
                          () => context.go('/reviews'),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        heading(tx('footer.contact_heading')),
                        link(
                          tx('footer.whatsapp', {
                            'phone': SiteInfo.phoneDisplay,
                          }),
                          () => openWhatsAppChat(context, ref, planGreeting),
                        ),
                        link(
                          tx('footer.contact_form'),
                          () => context.go('/contact'),
                        ),
                        link(
                          tx('footer.instagram'),
                          () => open(SiteInfo.instagramUrl),
                        ),
                        link(
                          tx('footer.facebook'),
                          () => open(SiteInfo.facebookUrl),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),
              Divider(color: fg.withValues(alpha: 0.15)),
              const SizedBox(height: 16),
              Text(
                tx('footer.copyright', {
                  'year': DateTime.now().year,
                  'name': SiteInfo.name,
                  'slogan': SiteInfo.slogan,
                }),
                style: t.bodySmall?.copyWith(color: muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
