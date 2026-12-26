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
import '../../shared/smooth_scroll.dart';
import '../catalog/catalog_models.dart';
import '../catalog/catalog_providers.dart';
import '../catalog/catalog_repository.dart';
import '../catalog/widgets/item_card.dart';
import '../cms/amc_page.dart' show amcEnquiryPath;
import '../cms/cms_models.dart';
import '../cms/cms_repository.dart';
import '../cms/transformations_section.dart';
import '../gallery/gallery_items.dart';
import '../gallery/gallery_viewer.dart';
import '../leads/inquiry_models.dart';
import '../reviews/review_repository.dart';
import '../reviews/widgets/review_carousel.dart';
import '../site/bubbles.dart';
import '../site/page_layout.dart';
import '../site/site_footer.dart';
import '../theme/build_theme.dart';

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
const _gold = SiteColors.primary;

double _sectionPad(BuildContext c) =>
    c.responsive(mobile: 72.0, tablet: 88.0, desktop: 104.0);

// ===========================================================================

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Each section is its own layer: scrolling moves finished pictures instead
    // of redrawing the whole page on every frame.
    const sections = [
      _Hero(),
      _Offerings(),
      _SelectedWork(),
      _Transformations(),
      _FromOurTanks(),
      _Process(),
      _Statement(),
      _CarePlans(),
      _Shop(),
      _KeeperNotes(),
      _Voices(),
      ClosingCta(),
      SiteFooter(),
    ];
    return InViewScope(
      child: SmoothScroll(
        builder: (context, controller) => SingleChildScrollView(
          controller: controller,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final s in sections) RepaintBoundary(child: s)],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared section pieces
// ---------------------------------------------------------------------------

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

    // At least [height] tall; grows when enlarged text needs more room.
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height, minWidth: double.infinity),
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          const Positioned.fill(child: ColoredBox(color: _ink)),
          Positioned.fill(
            child: AnimatedBuilder(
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
          ),
          // Bottom-weighted shade: the text sits over the dark substrate.
          // On phones the copy block is taller, so the shade starts higher.
          Positioned.fill(
            child: DecoratedBox(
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
          ),
          const Positioned.fill(child: Bubbles()),
          ResponsiveContainer(
            child: Padding(
              padding: EdgeInsets.only(top: 32, bottom: mobile ? 32 : 72),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  rise(eyebrow, const Eyebrow(heroEyebrow)),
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
                        PrimaryButton(
                          label: primaryCtaLabel,
                          onPressed: () => context.go(
                            contactPath(ServiceCategory.customAquascapeBuild),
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

// ---------------------------------------------------------------------------
// 2. Offerings: what exactly they make (index list + the real tank video)
// ---------------------------------------------------------------------------

class _Offerings extends ConsumerWidget {
  const _Offerings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mediaUrl = ref.watch(mediaUrlProvider);
    // Null while loading: a plain panel, not a flash of the wrong video.
    final tank = ref.watch(homeVideoProvider).value;
    final mobile = context.isMobile;
    final desktop = context.isDesktop;

    final list = Column(
      children: [
        for (var i = 0; i < _offerings.length; i++)
          _OfferingRow(index: i + 1, offering: _offerings[i]),
      ],
    );

    final video = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: AspectRatio(
        aspectRatio: 9 / 16,
        child: tank == null
            ? const ColoredBox(color: _ink)
            : LazyMedia(
                // The video only loads once it is nearly on screen;
                // until then, and if autoplay is blocked, the poster shows.
                screens: 0.15,
                placeholder: AppNetworkImage(
                  url: mediaUrl(tank.posterPath),
                  placeholderColor: _ink,
                ),
                child: OnScreen(
                  // A playing video costs extra on every frame of the page, so it is only
                  // there while it can be seen.
                  offScreen: AppNetworkImage(
                    url: mediaUrl(tank.posterPath),
                    placeholderColor: _ink,
                  ),
                  child: SiteVideo(
                    url: mediaUrl(tank.videoPath),
                    posterUrl: mediaUrl(tank.posterPath),
                    semanticLabel: tank.semanticLabel,
                  ),
                ),
              ),
      ),
    );

    final caption = Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        tank?.caption ?? '',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );

    return _Band(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading(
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
          contactPath(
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

    Widget tile(int i, {required double ratio}) =>
        _ProjectTile(project: withPhotos[i], ratio: ratio);

    final Widget grid;
    if (desktop && withPhotos.length >= 3) {
      grid = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 7,
            child: _ProjectTile(
              project: withPhotos[0],
              ratio: 6 / 5,
              large: true,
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
                ? _ProjectTile(
                    project: withPhotos[0],
                    ratio: 4 / 3,
                    large: true,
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
          SectionHeading(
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
            borderRadius: BorderRadius.circular(12),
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
                        borderRadius: BorderRadius.circular(12),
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
    return const _Band(top: false, child: TransformationsSection());
  }
}

/// A few photos from the gallery; tapping one opens it full screen.
class _FromOurTanks extends StatelessWidget {
  const _FromOurTanks();

  static const _names = [
    'blue-rams',
    'vertical-vivarium',
    'tetras-red-stems',
    'bucephalandra-wood',
    'red-shrimp',
    'discus-portrait',
    'pink-stems',
    'rainbowfish-serpae',
  ];

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final n in _names) galleryItems.firstWhere((g) => g.name == n),
    ];
    final columns = context.isMobile ? 2 : 4;
    final gap = context.isMobile ? 10.0 : 16.0;
    return _Band(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            eyebrow: 'Gallery',
            title: 'From our tanks',
            trailing: ArrowLink(
              label: 'See all photos and videos',
              onPressed: () => context.go('/gallery'),
            ),
          ),
          for (var r = 0; r < items.length; r += columns) ...[
            if (r > 0) SizedBox(height: gap),
            Row(
              children: [
                for (var i = r; i < r + columns; i++) ...[
                  if (i > r) SizedBox(width: gap),
                  Expanded(
                    child: GalleryTile(items: items, index: i, ratio: 1),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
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
      return horizontal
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
            );
    }

    return _Band(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading(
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
        const Eyebrow('Our approach'),
        const SizedBox(height: 20),
        Text(
          'Nature, design, harmony.',
          style: (mobile ? t.displaySmall : t.displayMedium)?.copyWith(
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 24),
        ConstrainedBox(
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
        if (stats.isNotEmpty) ...[
          const SizedBox(height: 40),
          _Figures(stats.take(4).toList()),
        ],
        const SizedBox(height: 32),
        ArrowLink(
          label: 'About ScaFolia',
          color: _gold,
          onPressed: () => context.go('/about'),
        ),
      ],
    );

    final banner = ClipRRect(
      borderRadius: BorderRadius.circular(12),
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
          SectionHeading(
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
          EqualHeightGrid(
            columns: columns,
            children: [
              for (var i = 0; i < shown.length; i++) _PlanCard(tier: shown[i]),
            ],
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
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(12),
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
            const Spacer(),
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
          SectionHeading(
            eyebrow: 'Plants & supplies',
            title: 'Build your own, with what we use',
            intro: 'The plants, stone, wood and equipment from our own builds.',
            trailing: ArrowLink(
              label: 'Open the catalog',
              onPressed: () => context.go('/catalog'),
            ),
          ),
          if (cats.isNotEmpty)
            Wrap(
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
          if (entries.isNotEmpty) ...[
            const SizedBox(height: 32),
            SizedBox(
              height: 376,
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
                        variants: e.variants,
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
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Keeper's notes: general fishkeeping advice, useful before buying anything
// ---------------------------------------------------------------------------

const _notes = [
  (
    Icons.water_drop_outlined,
    'Cycle before you stock',
    'Let a new tank run for four to six weeks so helpful bacteria can '
        'settle. Add fish once ammonia and nitrite both test at zero.',
  ),
  (
    Icons.wb_sunny_outlined,
    'Go easy on the light',
    'Six to eight hours a day suits most planted tanks. Longer days tend to '
        'feed algae rather than plants.',
  ),
  (
    Icons.event_repeat_outlined,
    'Little and often',
    'Change about a quarter of the water each week. Treat new water for '
        'chlorine and match the tank temperature.',
  ),
  (
    Icons.groups_outlined,
    'Keep them company',
    'Tetras and other shoaling fish feel safe in numbers. In groups of six '
        'or more they are calmer and show better colour.',
  ),
];

class _KeeperNotes extends StatelessWidget {
  const _KeeperNotes();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return _Band(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading(
            eyebrow: 'Keeper’s notes',
            title: 'Happy fish start with calm water',
            intro:
                'Four habits that make the biggest difference to a new tank.',
          ),
          EqualHeightGrid(
            columns: context.responsive(mobile: 1, tablet: 2, desktop: 4),
            children: [
              for (final (icon, title, text) in _notes)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, size: 28, color: scheme.secondary),
                      const SizedBox(height: 20),
                      Text(title, style: t.headlineSmall),
                      const SizedBox(height: 10),
                      Text(text, style: t.bodyMedium?.copyWith(height: 1.6)),
                    ],
                  ),
                ),
            ],
          ),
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
          SectionHeading(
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
          ReviewCarousel(
            reviews: reviews.take(6).toList(),
            viewportFraction: context.responsive(
              mobile: 0.92,
              tablet: 1 / 2,
              desktop: 1 / 3,
            ),
          ),
        ],
      ),
    );
  }
}
