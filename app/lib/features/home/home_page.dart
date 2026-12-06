import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/media/media_url.dart';
import '../../core/responsive.dart';
import '../../core/site_info.dart';
import '../../shared/app_network_image.dart';
import '../../shared/motion.dart';
import '../../shared/sample_label.dart';
import '../../shared/site_video.dart';
import '../cart/url_opener.dart';
import '../cart/whatsapp_link_builder.dart';
import '../catalog/catalog_models.dart';
import '../catalog/catalog_providers.dart';
import '../catalog/catalog_repository.dart';
import '../catalog/widgets/item_card.dart';
import '../cms/amc_page.dart' show amcEnquiryPath;
import '../cms/cms_models.dart';
import '../cms/cms_repository.dart';
import '../cms/transformations_section.dart';
import '../leads/inquiry_models.dart';
import '../reviews/review_repository.dart';
import '../reviews/widgets/review_carousel.dart';

// ===========================================================================
// Copy. Wording is drawn from the client's own materials: the "Crafting
// Nature" slogan, "Nature, design, harmony", "We craft living worlds that
// inspire peace", and the five offerings on the brand banner. Edit here.
// Products, figures, projects, plans and reviews come from the admin panel.
// ===========================================================================

const heroEyebrow = 'ScaFolia · Crafting Nature';
const heroTitle = 'We craft living worlds that inspire peace.';
const heroSubtitle =
    'Planted aquariums, terrariums, vertical greens and water features, '
    'designed, built and cared for by ScaFolia.';
const primaryCtaLabel = 'Plan your aquascape';

class _Offering {
  const _Offering(this.name, this.text, this.service);
  final String name;
  final String text;
  final ServiceCategory service;
}

/// The five offerings listed on the client's brand banner.
const _offerings = [
  _Offering(
    'Aquariums',
    'Planted nature, Iwagumi and Dutch layouts, from desk nanos to '
        'statement tanks.',
    ServiceCategory.customAquascapeBuild,
  ),
  _Offering(
    'Terrariums',
    'Closed and open glass gardens of moss, stone and small plants that ask '
        'for very little care.',
    ServiceCategory.paludariumTerrariumBuild,
  ),
  _Offering(
    'Vertical greens',
    'Living plant and moss walls that bring a calm green surface to rooms, '
        'balconies and offices.',
    ServiceCategory.general,
  ),
  _Offering(
    'Water features',
    'Paludariums and small water features where land plants meet moving '
        'water.',
    ServiceCategory.paludariumTerrariumBuild,
  ),
  _Offering(
    'Hardscape',
    'Stone and driftwood chosen and placed by hand: the structure every '
        'layout grows from.',
    ServiceCategory.customAquascapeBuild,
  ),
];

const _steps = [
  (
    'Share your space',
    'Send a photo of the corner, wall or desk you have in mind, with rough '
        'sizes and how much upkeep suits you.',
  ),
  (
    'Design and quote',
    'We sketch the hardscape and planting, pick livestock that fits, and '
        'send a clear quote.',
  ),
  (
    'Build and grow in',
    'We set up, plant and cycle the tank, then let it settle before it is '
        'handed over.',
  ),
  (
    'Care that lasts',
    'You get simple care notes, and a maintenance plan if you would rather '
        'we keep it at its best.',
  ),
];

// ===========================================================================
// Design tokens for the home page
// ===========================================================================

/// The logo's black, used for the hero, statement band and footer.
const _ink = Color(SiteInfo.brandBlack);

/// Gold from the logo, for small accents on dark areas.
const _gold = Color(0xFFC9A46A);

double _sectionPad(BuildContext c) =>
    c.responsive(mobile: 72.0, tablet: 96.0, desktop: 128.0);

String _contactPath(ServiceCategory s, [String? message]) => Uri(
  path: '/contact',
  queryParameters: {'service': s.dbValue, 'message': ?message},
).toString();

// ===========================================================================

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const InViewScope(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Hero(),
            _Offerings(),
            _SelectedWork(),
            _Transformations(),
            _Process(),
            _Statement(),
            _CarePlans(),
            _Shop(),
            _Voices(),
            _FinalCta(),
            SiteFooter(),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared section pieces
// ---------------------------------------------------------------------------

/// Small uppercase label above a section heading.
class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text, {this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: Theme.of(context).textTheme.labelMedium?.copyWith(
      color: color ?? Theme.of(context).colorScheme.primary,
      letterSpacing: 2.4,
      fontWeight: FontWeight.w700,
    ),
  );
}

/// Section heading in the display serif, with optional eyebrow and intro.
class _Heading extends StatelessWidget {
  const _Heading({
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
        if (eyebrow != null) ...[
          _Eyebrow(eyebrow!),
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
    return Reveal(
      child: Padding(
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
      ),
    );
  }
}

/// Padded, width-capped section. [color] paints edge to edge.
class _Band extends StatelessWidget {
  const _Band({required this.child, this.color, this.top = true});
  final Widget child;
  final Color? color;
  final bool top;

  @override
  Widget build(BuildContext context) {
    final pad = _sectionPad(context);
    final body = Padding(
      padding: EdgeInsets.only(top: top ? pad : 0, bottom: pad),
      child: ResponsiveContainer(child: child),
    );
    return color == null ? body : ColoredBox(color: color!, child: body);
  }
}

/// Image whose inner picture eases in on hover/focus (the frame stays put).
class _ZoomOnHover extends StatelessWidget {
  const _ZoomOnHover({required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: active ? 1.04 : 1,
    duration: Motion.medium,
    curve: Motion.settle,
    child: child,
  );
}

// ---------------------------------------------------------------------------
// 1. Hero: what ScaFolia is, one clear action
// ---------------------------------------------------------------------------

/// Full-bleed real tank photo with a coordinated entrance: the photo settles
/// from a slight zoom while the eyebrow, headline, copy and actions rise in
/// sequence. Starts on the first frame (as the HTML loader fades) and never
/// waits for the image: until it arrives the frame is the brand black.
class _Hero extends ConsumerStatefulWidget {
  const _Hero();

  @override
  ConsumerState<_Hero> createState() => _HeroState();
}

class _HeroState extends ConsumerState<_Hero>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  );
  Timer? _start;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.isAnimating || _c.isCompleted || _start != null) return;
    if (reduceMotion(context)) {
      _c.value = 1;
    } else {
      // Lets the HTML loader begin fading before the hero moves.
      _start = Timer(const Duration(milliseconds: 200), () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _start?.cancel();
    _c.dispose();
    super.dispose();
  }

  Animation<double> _seg(double a, double b) => CurvedAnimation(
    parent: _c,
    curve: Interval(a, b, curve: Motion.settle),
  );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final mediaUrl = ref.watch(mediaUrlProvider);
    final mobile = context.isMobile;
    final screen = MediaQuery.sizeOf(context);
    // Most of the first screen, leaving a hint of the next section.
    final height = mobile
        ? math.max(520.0, screen.height * 0.82)
        : math.min(math.max(560.0, screen.height * 0.86), 860.0);

    final media = _seg(0, 1);
    final eyebrow = _seg(0.18, 0.55);
    final line = _seg(0.24, 0.66);
    final copy = _seg(0.42, 0.8);
    final cta = _seg(0.52, 0.92);

    Widget rise(Animation<double> a, Widget child, {double by = 24}) =>
        AnimatedBuilder(
          animation: a,
          child: child,
          builder: (context, child) => Opacity(
            opacity: a.value,
            alwaysIncludeSemantics: true,
            child: Transform.translate(
              offset: Offset(0, (1 - a.value) * by),
              child: child,
            ),
          ),
        );

    final headlineStyle =
        (mobile
                ? t.displaySmall
                : (screen.width >= 1200 ? t.displayLarge : t.displayMedium))
            ?.copyWith(color: Colors.white);

    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: _ink),
          AnimatedBuilder(
            animation: media,
            builder: (context, child) =>
                Transform.scale(scale: 1.1 - 0.1 * media.value, child: child),
            child: AppNetworkImage(
              url: mediaUrl(mobile ? SiteInfo.heroTall : SiteInfo.heroWide),
              alignment: mobile
                  ? const Alignment(0, 0.2)
                  : const Alignment(0.3, -0.1),
              placeholderColor: _ink,
              semanticLabel:
                  'A densely planted aquarium with red and green stem plants',
            ),
          ),
          // Bottom-weighted shade: the text sits over the dark substrate.
          // On phones the copy block is taller, so the shade starts higher.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: mobile
                    ? const [0, 0.22, 0.5, 1]
                    : const [0, 0.38, 0.72, 1],
                colors: const [
                  Color(0x33010206),
                  Color(0x14010206),
                  Color(0xC7010206),
                  Color(0xF5010206),
                ],
              ),
            ),
          ),
          ResponsiveContainer(
            child: Padding(
              padding: EdgeInsets.only(bottom: mobile ? 32 : 72),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  rise(eyebrow, const _Eyebrow(heroEyebrow, color: _gold)),
                  const SizedBox(height: 16),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    // The headline rises inside a clip: a masked line reveal.
                    child: ClipRect(
                      child: AnimatedBuilder(
                        animation: line,
                        builder: (context, child) => FractionalTranslation(
                          translation: Offset(0, 1 - line.value),
                          child: child,
                        ),
                        // On wide screens, break where the phrase breathes
                        // instead of leaving "peace." alone on a line.
                        child: Text(
                          mobile
                              ? heroTitle
                              : heroTitle.replaceFirst(' that', '\nthat'),
                          style: headlineStyle,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  rise(
                    copy,
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 540),
                      child: Text(
                        heroSubtitle,
                        style: (mobile ? t.bodyLarge : t.titleMedium)?.copyWith(
                          color: Colors.white.withValues(alpha: 0.86),
                          height: 1.55,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  rise(
                    cta,
                    Wrap(
                      spacing: 20,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _PrimaryButton(
                          label: primaryCtaLabel,
                          onPressed: () => context.go(
                            _contactPath(ServiceCategory.customAquascapeBuild),
                          ),
                        ),
                        ArrowLink(
                          label: 'Shop plants & supplies',
                          color: Colors.white,
                          onPressed: () => context.go('/catalog'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Gold pill button with a hover/focus lift. One per screen at most.
class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.onPressed});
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
          backgroundColor: _gold,
          foregroundColor: _ink,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          textStyle: Theme.of(context).textTheme.labelLarge
              ?.copyWith(fontWeight: FontWeight.w700),
          elevation: active ? 6 : 0,
          shadowColor: _gold.withValues(alpha: 0.5),
        ),
        child: Text(label),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// 2. Offerings: what exactly they make (index list + the real tank video)
// ---------------------------------------------------------------------------

class _Offerings extends ConsumerWidget {
  const _Offerings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mediaUrl = ref.watch(mediaUrlProvider);
    final mobile = context.isMobile;
    final desktop = context.isDesktop;

    final list = Column(
      children: [
        for (var i = 0; i < _offerings.length; i++)
          Reveal(
            delay: Duration(milliseconds: 70 * i),
            child: _OfferingRow(index: i + 1, offering: _offerings[i]),
          ),
      ],
    );

    final video = MaskReveal(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: AspectRatio(
          aspectRatio: 9 / 16,
          child: LazyMedia(
            // The video (about 2 MB) only loads once it is nearly on screen;
            // until then, and if autoplay is blocked, the poster shows.
            screens: 0.15,
            placeholder: AppNetworkImage(
              url: mediaUrl(SiteInfo.tankVideoPoster),
              placeholderColor: _ink,
            ),
            child: SiteVideo(
              url: mediaUrl(SiteInfo.tankVideo),
              posterUrl: mediaUrl(SiteInfo.tankVideoPoster),
              semanticLabel:
                  'Cardinal tetras swimming past driftwood and Java fern',
            ),
          ),
        ),
      ),
    );

    final caption = Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        'Driftwood, Java fern and cardinal tetras in one of our tanks.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );

    return _Band(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Heading(
            eyebrow: 'What we create',
            title: 'Five ways to bring nature indoors',
            intro:
                'Every piece is planned around the space it lives in: the '
                'light it gets, the view it frames and the time you want '
                'to spend on it.',
          ),
          if (mobile)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                list,
                const SizedBox(height: 40),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: Column(children: [video, caption]),
                  ),
                ),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: desktop ? 7 : 6, child: list),
                SizedBox(width: desktop ? 72 : 32),
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [video, caption],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _OfferingRow extends StatelessWidget {
  const _OfferingRow({required this.index, required this.offering});
  final int index;
  final _Offering offering;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final mobile = context.isMobile;
    return HoverFocus(
      builder: (context, active) => InkWell(
        onTap: () => context.go(
          _contactPath(
            offering.service,
            "Hi, I'm interested in ${offering.name.toLowerCase()}.",
          ),
        ),
        child: AnimatedContainer(
          duration: Motion.medium,
          curve: Motion.settle,
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: active ? scheme.primary : scheme.outlineVariant,
                width: active ? 1.5 : 1,
              ),
            ),
          ),
          padding: EdgeInsets.symmetric(vertical: mobile ? 20 : 26),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: mobile ? 40 : 64,
                child: Text(
                  index.toString().padLeft(2, '0'),
                  style: t.titleMedium?.copyWith(
                    color: scheme.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Expanded(
                child: AnimatedSlide(
                  offset: Offset(active ? 0.015 : 0, 0),
                  duration: Motion.medium,
                  curve: Motion.settle,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        offering.name,
                        style: mobile ? t.headlineSmall : t.headlineMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        offering.text,
                        style: t.bodyMedium?.copyWith(height: 1.55),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              AnimatedOpacity(
                opacity: active || mobile ? 1 : 0.35,
                duration: Motion.fast,
                child: AnimatedSlide(
                  offset: Offset(active ? 0.2 : 0, 0),
                  duration: Motion.fast,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Icon(
                      Icons.arrow_outward,
                      color: scheme.primary,
                      semanticLabel: 'Enquire about ${offering.name}',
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
}

// ---------------------------------------------------------------------------
// 3. Selected work: proof (portfolio)
// ---------------------------------------------------------------------------

class _SelectedWork extends ConsumerWidget {
  const _SelectedWork();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects =
        ref.watch(portfolioProvider(null)).value ?? const <PortfolioProject>[];
    final withPhotos = projects
        .where((p) => (p.imagePath ?? '').isNotEmpty)
        .take(3)
        .toList();
    if (withPhotos.isEmpty) return const SizedBox.shrink();
    final desktop = !context.isMobile;

    Widget tile(int i, {required double ratio}) => Reveal(
      delay: Duration(milliseconds: 120 * i),
      child: _ProjectTile(project: withPhotos[i], ratio: ratio),
    );

    final Widget grid;
    if (desktop && withPhotos.length >= 3) {
      grid = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 7,
            child: MaskReveal(
              // 6:5 on the left balances two 16:9 tiles (plus the gap) on
              // the right at the 7:5 column split.
              child: _ProjectTile(
                project: withPhotos[0],
                ratio: 6 / 5,
                large: true,
              ),
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            flex: 5,
            child: Column(
              children: [
                tile(1, ratio: 16 / 9),
                const SizedBox(height: 24),
                tile(2, ratio: 16 / 9),
              ],
            ),
          ),
        ],
      );
    } else {
      grid = Column(
        children: [
          for (var i = 0; i < withPhotos.length; i++) ...[
            if (i > 0) const SizedBox(height: 20),
            i == 0
                ? MaskReveal(
                    child: _ProjectTile(
                      project: withPhotos[0],
                      ratio: 4 / 3,
                      large: true,
                    ),
                  )
                : tile(i, ratio: 4 / 3),
          ],
        ],
      );
    }

    return _Band(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Heading(
            eyebrow: 'Selected work',
            title: 'Layouts we have grown',
            trailing: ArrowLink(
              label: 'See the full portfolio',
              onPressed: () => context.go('/portfolio'),
            ),
          ),
          grid,
        ],
      ),
    );
  }
}

class _ProjectTile extends ConsumerWidget {
  const _ProjectTile({
    required this.project,
    required this.ratio,
    this.large = false,
  });

  final PortfolioProject project;
  final double ratio;
  final bool large;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final mediaUrl = ref.watch(mediaUrlProvider);
    return HoverFocus(
      builder: (context, active) => Semantics(
        button: true,
        label: '${project.title}, ${project.style.label}',
        child: InkWell(
          onTap: () => context.go('/portfolio'),
          // Our own ring (below) replaces the default grey highlight.
          focusColor: Colors.transparent,
          hoverColor: Colors.transparent,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: AspectRatio(
              aspectRatio: ratio,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _ZoomOnHover(
                    active: active,
                    child: LazyMedia(
                      placeholder: const ImagePlaceholder(),
                      child: AppNetworkImage(url: mediaUrl(project.imagePath!)),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.5, 1],
                        colors: [Color(0x00000000), Color(0xCC000000)],
                      ),
                    ),
                  ),
                  if (project.isSample)
                    const Positioned(
                      top: 12,
                      left: 12,
                      child: SampleLabel(text: 'Sample project', onDark: true),
                    ),
                  IgnorePointer(
                    child: AnimatedContainer(
                      duration: Motion.fast,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: active ? _gold : Colors.transparent,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 18,
                    child: ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            [
                              project.style.label,
                              ?project.tankSize,
                            ].join('  ·  ').toUpperCase(),
                            style: t.labelSmall?.copyWith(
                              color: _gold,
                              letterSpacing: 1.6,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            project.title,
                            style: (large ? t.headlineMedium : t.headlineSmall)
                                ?.copyWith(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Before/after sliders (the section hides itself when there are none).
class _Transformations extends ConsumerWidget {
  const _Transformations();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(transformationsProvider).value ?? const [];
    if (items.isEmpty) return const SizedBox.shrink();
    return const _Band(
      top: false,
      child: Reveal(child: TransformationsSection()),
    );
  }
}

// ---------------------------------------------------------------------------
// 4. Process: what working with them is like
// ---------------------------------------------------------------------------

class _Process extends StatelessWidget {
  const _Process();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final horizontal = context.isDesktop;

    Widget step(int i) {
      final (title, text) = _steps[i];
      final number = Text(
        '${i + 1}',
        style: t.displaySmall?.copyWith(color: scheme.primary, height: 1),
      );
      final body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: t.titleLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(text, style: t.bodyMedium?.copyWith(height: 1.6)),
        ],
      );
      return Reveal(
        delay: Duration(milliseconds: 110 * i),
        child: horizontal
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  number,
                  const SizedBox(height: 16),
                  Divider(color: scheme.primary, thickness: 1.5, height: 1),
                  const SizedBox(height: 20),
                  body,
                ],
              )
            : Padding(
                padding: const EdgeInsets.only(bottom: 28),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 56, child: number),
                    Expanded(child: body),
                  ],
                ),
              ),
      );
    }

    return _Band(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Heading(
            eyebrow: 'How it works',
            title: 'From a photo of your space to a tank that thrives',
          ),
          if (horizontal)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < _steps.length; i++) ...[
                  if (i > 0) const SizedBox(width: 40),
                  Expanded(child: step(i)),
                ],
              ],
            )
          else
            Column(children: [for (var i = 0; i < _steps.length; i++) step(i)]),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 5. Statement: who they are (dark band, the brand banner, figures)
// ---------------------------------------------------------------------------

class _Statement extends ConsumerWidget {
  const _Statement();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final mediaUrl = ref.watch(mediaUrlProvider);
    final stats = ref.watch(milestonesProvider).value ?? const <Milestone>[];
    final mobile = context.isMobile;

    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Reveal(child: _Eyebrow('Our approach', color: _gold)),
        const SizedBox(height: 20),
        Reveal(
          delay: const Duration(milliseconds: 100),
          child: Text(
            'Nature, design, harmony.',
            style: (mobile ? t.displaySmall : t.displayMedium)?.copyWith(
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Reveal(
          delay: const Duration(milliseconds: 200),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Text(
              'ScaFolia began with aquascaping: shaping stone, wood and plants '
              'into small landscapes under water. The same eye now goes into '
              'terrariums, paludariums and living walls. We choose hardy '
              'plants that suit your light, build with care for the animals '
              'that will live there, and stay on hand once it is set up.',
              style: t.bodyLarge?.copyWith(
                color: Colors.white.withValues(alpha: 0.8),
                height: 1.7,
              ),
            ),
          ),
        ),
        if (stats.isNotEmpty) ...[
          const SizedBox(height: 40),
          Reveal(
            delay: const Duration(milliseconds: 300),
            child: _Figures(stats.take(4).toList()),
          ),
        ],
        const SizedBox(height: 32),
        Reveal(
          delay: const Duration(milliseconds: 350),
          child: ArrowLink(
            label: 'About ScaFolia',
            color: _gold,
            onPressed: () => context.go('/about'),
          ),
        ),
      ],
    );

    final banner = MaskReveal(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: AspectRatio(
          aspectRatio: 9 / 16,
          child: LazyMedia(
            placeholder: const ColoredBox(color: _ink),
            child: AppNetworkImage(
              url: mediaUrl(SiteInfo.bannerVertical),
              placeholderColor: _ink,
              semanticLabel:
                  'ScaFolia brand artwork: Crafting Nature. Aquascaping, '
                  'terrariums, landscapes and living spaces',
            ),
          ),
        ),
      ),
    );

    return _Band(
      color: _ink,
      child: mobile
          ? words
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 4, child: banner),
                SizedBox(width: context.isDesktop ? 96 : 40),
                Expanded(flex: 6, child: words),
              ],
            ),
    );
  }
}

class _Figures extends StatelessWidget {
  const _Figures(this.stats);
  final List<Milestone> stats;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final anySample = stats.any((m) => m.isSample);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 40,
          runSpacing: 24,
          children: [
            for (final m in stats)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${m.value}${m.suffix}',
                    style: t.displaySmall?.copyWith(color: _gold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    m.label,
                    style: t.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
          ],
        ),
        if (anySample) ...[
          const SizedBox(height: 16),
          const SampleLabel(text: 'Sample figures', onDark: true),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 6. Care plans: what happens after it is built (a real comparison)
// ---------------------------------------------------------------------------

class _CarePlans extends ConsumerWidget {
  const _CarePlans();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tiers = ref.watch(amcTiersProvider).value ?? const <AmcTier>[];
    if (tiers.isEmpty) return const SizedBox.shrink();
    final columns = context.responsive(mobile: 1, tablet: 2, desktop: 3);
    final shown = tiers.take(3).toList();

    return _Band(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Heading(
            eyebrow: 'Care plans',
            title: 'Kept at its best, visit after visit',
            intro:
                'Planted tanks change every week. A care plan keeps the water '
                'healthy, the plants trimmed and the glass clear.',
            trailing: ArrowLink(
              label: 'Compare all plans',
              onPressed: () => context.go('/amc'),
            ),
          ),
          LayoutBuilder(
            builder: (context, c) {
              const gap = 20.0;
              final w = (c.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (var i = 0; i < shown.length; i++)
                    SizedBox(
                      width: w,
                      child: Reveal(
                        delay: Duration(milliseconds: 100 * i),
                        child: _PlanCard(tier: shown[i]),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.tier});
  final AmcTier tier;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return HoverFocus(
      builder: (context, active) => AnimatedContainer(
        duration: Motion.medium,
        curve: Motion.settle,
        transform: Matrix4.translationValues(0, active ? -4 : 0, 0),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: active ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (tier.isSample) ...[
              const SampleLabel(text: 'Sample plan'),
              const SizedBox(height: 12),
            ],
            Text(tier.name, style: t.headlineSmall),
            if ((tier.priceText ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                tier.priceText!,
                style: t.titleMedium?.copyWith(color: scheme.primary),
              ),
            ],
            const SizedBox(height: 20),
            for (final f in tier.features)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check, size: 18, color: scheme.primary),
                    const SizedBox(width: 10),
                    Expanded(child: Text(f)),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            ArrowLink(
              label: 'Ask about this plan',
              onPressed: () => context.go(amcEnquiryPath(tier)),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 7. Shop: for people who want to build their own
// ---------------------------------------------------------------------------

class _Shop extends ConsumerWidget {
  const _Shop();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats =
        ref.watch(categoriesProvider).asData?.value ?? const <Category>[];
    final entries =
        ref.watch(featuredProvider).asData?.value ?? const <CatalogListEntry>[];
    if (cats.isEmpty && entries.isEmpty) return const SizedBox.shrink();
    final mediaUrl = ref.watch(mediaUrlProvider);
    final scheme = Theme.of(context).colorScheme;

    return _Band(
      color: scheme.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Heading(
            eyebrow: 'Plants & supplies',
            title: 'Build your own, with what we use',
            intro:
                'The plants, stone, wood and equipment from our own builds. '
                'Order on WhatsApp and we confirm availability and delivery.',
            trailing: ArrowLink(
              label: 'Open the catalogue',
              onPressed: () => context.go('/catalog'),
            ),
          ),
          if (cats.isNotEmpty)
            Reveal(
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final c in cats)
                    ActionChip(
                      label: Text(c.name),
                      onPressed: () => context.go('/catalog?category=${c.id}'),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                    ),
                ],
              ),
            ),
          if (entries.isNotEmpty) ...[
            const SizedBox(height: 32),
            Reveal(
              delay: const Duration(milliseconds: 120),
              child: SizedBox(
                height: 430,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: entries.length,
                  separatorBuilder: (context, i) => const SizedBox(width: 16),
                  itemBuilder: (context, i) {
                    final e = entries[i];
                    return SizedBox(
                      width: 240,
                      child: LazyMedia(
                        placeholder: const Card(child: SizedBox.expand()),
                        child: ItemCard(
                          item: e.item,
                          imageUrl: e.imagePath == null
                              ? null
                              : mediaUrl(e.imagePath!),
                          onTap: () => context.go('/catalog/${e.item.slug}'),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 8. Voices: reviews
// ---------------------------------------------------------------------------

class _Voices extends ConsumerWidget {
  const _Voices();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviews = ref.watch(approvedReviewsProvider).value ?? const [];
    if (reviews.isEmpty) return const SizedBox.shrink();
    final allSample = reviews.every((r) => r.isSample);
    return _Band(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Heading(
            eyebrow: 'Reviews',
            title: 'In clients’ words',
            intro: allSample
                ? 'Sample reviews, shown to demonstrate this section until '
                      'real ones are approved.'
                : null,
            trailing: ArrowLink(
              label: 'Read all reviews',
              onPressed: () => context.go('/reviews'),
            ),
          ),
          Reveal(
            child: ReviewCarousel(
              reviews: reviews.take(6).toList(),
              viewportFraction: context.responsive(
                mobile: 0.92,
                tablet: 0.6,
                desktop: 0.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 9. Final call to action
// ---------------------------------------------------------------------------

Future<void> _openWhatsApp(BuildContext context, WidgetRef ref) async {
  String? url;
  try {
    url = ref
        .read(whatsAppLinkBuilderProvider)
        .chatUrl('Hello ScaFolia! I would like to plan a new tank.');
  } catch (_) {
    url = null; // WhatsApp number not configured
  }
  final ok = url != null && await ref.read(urlOpenerProvider)(Uri.parse(url));
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('We could not open WhatsApp.')),
      );
  }
}

class _FinalCta extends ConsumerWidget {
  const _FinalCta();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final mobile = context.isMobile;
    return ColoredBox(
      color: scheme.primary,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: mobile ? 64 : 96),
        child: ResponsiveContainer(
          child: Reveal(
            child: Column(
              crossAxisAlignment: mobile
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: [
                Text(
                  'Tell us about your space.',
                  textAlign: mobile ? TextAlign.start : TextAlign.center,
                  style: (mobile ? t.displaySmall : t.displayMedium)?.copyWith(
                    color: scheme.onPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Text(
                    'Send a photo of the corner, wall or desk you have in '
                    'mind. We will suggest a layout, plants and a care plan, '
                    'with no obligation.',
                    textAlign: mobile ? TextAlign.start : TextAlign.center,
                    style: t.bodyLarge?.copyWith(
                      color: scheme.onPrimary.withValues(alpha: 0.88),
                      height: 1.6,
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _PrimaryButton(
                      label: primaryCtaLabel,
                      onPressed: () => context.go(
                        _contactPath(ServiceCategory.customAquascapeBuild),
                      ),
                    ),
                    ArrowLink(
                      label: 'Or chat on WhatsApp',
                      color: scheme.onPrimary,
                      onPressed: () => _openWhatsApp(context, ref),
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
}

// ---------------------------------------------------------------------------
// Footer
// ---------------------------------------------------------------------------

/// Site footer with links and contact details. Business details live in
/// [SiteInfo].
class SiteFooter extends ConsumerWidget {
  const SiteFooter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final mediaUrl = ref.watch(mediaUrlProvider);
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
              color: active ? _gold : muted,
            ),
            child: Text(label),
          ),
        ),
      ),
    );

    Widget heading(String s) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _Eyebrow(s, color: _gold),
    );

    void open(String url) => ref.read(urlOpenerProvider)(Uri.parse(url));

    return ColoredBox(
      color: _ink,
      child: ResponsiveContainer(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 56),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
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
                              placeholder: const ColoredBox(color: _ink),
                              child: AppNetworkImage(
                                url: mediaUrl(SiteInfo.logoLockup),
                                fit: BoxFit.contain,
                                placeholderColor: _ink,
                                semanticLabel: '${SiteInfo.name} logo',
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
                      heading('Explore'),
                      link('Catalogue', () => context.go('/catalog')),
                      link('Portfolio', () => context.go('/portfolio')),
                      link('Care plans', () => context.go('/amc')),
                      link('About us', () => context.go('/about')),
                      link('Reviews', () => context.go('/reviews')),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      heading('Get in touch'),
                      link(
                        'WhatsApp ${SiteInfo.phoneDisplay}',
                        () => _openWhatsApp(context, ref),
                      ),
                      link('Contact form', () => context.go('/contact')),
                      link('Instagram', () => open(SiteInfo.instagramUrl)),
                      link('Facebook', () => open(SiteInfo.facebookUrl)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 40),
              Divider(color: fg.withValues(alpha: 0.15)),
              const SizedBox(height: 16),
              Text(
                '© ${DateTime.now().year} ${SiteInfo.name}. ${SiteInfo.slogan}.',
                style: t.bodySmall?.copyWith(color: muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
