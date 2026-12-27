import 'package:material_ui/material_ui.dart';

import '../../core/media/media_url.dart';
import '../../core/responsive.dart';
import '../../core/site_info.dart';
import '../../shared/app_network_image.dart';
import '../../shared/motion.dart';
import '../../shared/smooth_scroll.dart';
import '../theme/build_theme.dart';
import 'bubbles.dart';
import 'site_footer.dart';

/// Small uppercase label above a heading.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: Theme.of(context).textTheme.labelMedium?.copyWith(
      color: SiteColors.primary,
      letterSpacing: 2.4,
      fontWeight: FontWeight.w700,
    ),
  );
}

/// Section heading in the display serif, with optional eyebrow, intro and a
/// link on the right.
class SectionHeading extends StatelessWidget {
  const SectionHeading({
    super.key,
    required this.title,
    this.eyebrow,
    this.intro,
    this.trailing,
  });

  final String title;
  final String? eyebrow;
  final String? intro;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if ((eyebrow ?? '').isNotEmpty) ...[
          Eyebrow(eyebrow!),
          const SizedBox(height: 12),
        ],
        Text(title, style: context.isMobile ? t.headlineLarge : t.displaySmall),
        if (intro != null) ...[
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Text(intro!, style: t.bodyLarge?.copyWith(height: 1.6)),
          ),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 40),
      child: trailing == null || context.isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [heading, ?trailing],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: heading),
                trailing!,
              ],
            ),
    );
  }
}

/// Gold pill button with a hover/focus lift: the main action of a section.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => HoverFocus(
    builder: (context, active) => AnimatedSlide(
      offset: Offset(0, active ? -0.06 : 0),
      duration: Motion.fast,
      curve: Curves.easeOut,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: SiteColors.primary,
          foregroundColor: SiteColors.background,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          textStyle: Theme.of(context).textTheme.labelLarge
              ?.copyWith(fontWeight: FontWeight.w700),
          elevation: active ? 6 : 0,
          shadowColor: SiteColors.primary.withValues(alpha: 0.5),
        ),
        child: Text(label),
      ),
    ),
  );
}

/// Photo banner that opens every inner page.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.intro,
    this.image = SiteInfo.heroWide,
    this.alignment = const Alignment(0, 0.3),
  });

  final String eyebrow;
  final String title;
  final String? intro;

  /// A brand photo path from [SiteInfo].
  final String image;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final mobile = context.isMobile;
    return Stack(
      children: [
        Positioned.fill(
          child: AppNetworkImage(
            url: siteAssetUrl(image),
            alignment: alignment,
            placeholderColor: SiteColors.background,
          ),
        ),
        // Dark enough behind the words for easy reading, then melts into
        // the page.
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.55, 1],
                colors: [
                  Color(0x73010206),
                  Color(0xA6010206),
                  SiteColors.background,
                ],
              ),
            ),
          ),
        ),
        const Positioned.fill(child: Bubbles(count: 16)),
        ResponsiveContainer(
          child: Padding(
            padding: EdgeInsets.only(
              top: mobile ? 56 : 88,
              bottom: mobile ? 28 : 44,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow.isNotEmpty) ...[
                  Eyebrow(eyebrow),
                  const SizedBox(height: 12),
                ],
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: (mobile ? t.displaySmall : t.displayMedium)
                        ?.copyWith(color: Colors.white),
                  ),
                ),
                if (intro != null) ...[
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 580),
                    child: Text(
                      intro!,
                      style: t.bodyLarge?.copyWith(
                        color: Colors.white.withValues(alpha: 0.88),
                        height: 1.6,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A scrolling public page: header, content, optional call to action, footer.
class PublicPage extends StatelessWidget {
  const PublicPage({
    super.key,
    this.header,
    required this.child,
    this.callToAction = false,
  });

  final Widget? header;
  final Widget child;
  final bool callToAction;

  @override
  Widget build(BuildContext context) => InViewScope(
    child: SmoothScroll(
      builder: (context, controller) => SingleChildScrollView(
        controller: controller,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (header != null) RepaintBoundary(child: header),
            RepaintBoundary(
              child: ConstrainedBox(
                // Short pages still push the footer down, never up to the middle.
                constraints: BoxConstraints(
                  minHeight: MediaQuery.sizeOf(context).height * 0.45,
                ),
                child: ResponsiveContainer(
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: 24,
                      bottom: context.isMobile ? 56 : 88,
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
            if (callToAction) const RepaintBoundary(child: ClosingCta()),
            const RepaintBoundary(child: SiteFooter()),
          ],
        ),
      ),
    ),
  );
}

/// Cards in [columns] columns where every card in a row is as tall as the
/// tallest. Children must not contain a [LayoutBuilder].
class EqualHeightGrid extends StatelessWidget {
  const EqualHeightGrid({
    super.key,
    required this.columns,
    required this.children,
    this.gap = 20,
  });

  final int columns;
  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var start = 0; start < children.length; start += columns) ...[
        if (start > 0) SizedBox(height: gap),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = start; i < start + columns; i++) ...[
                if (i > start) SizedBox(width: gap),
                Expanded(
                  child: i < children.length ? children[i] : const SizedBox(),
                ),
              ],
            ],
          ),
        ),
      ],
    ],
  );
}
