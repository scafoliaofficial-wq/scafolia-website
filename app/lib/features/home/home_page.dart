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
import '../reviews/review_models.dart';
import '../reviews/widgets/review_carousel.dart';
import '../reviews/widgets/star_rating.dart';
import 'aquarium_backdrop.dart';
import 'home_scene.dart';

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
const finaleEyebrow = 'Aquarium Installation & Maintenance';
const finaleTitle = 'Tell us about your space.';
const quoteLabel = 'Get a Quote';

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

const _ink = sceneInk;
const _gold = sceneGold;

/// How far the aquarium is built (0 = empty glass, 1 = finished) as each
/// section reaches the middle of the screen (its centre, or for a tall one a
/// quarter of a screen below its top); in between, the frames follow the
/// scroll.
/// Frame numbers are those of the 181 frames in assets/aquarium/. A section
/// with nothing to show is skipped and the build runs on to the next.
abstract final class _Build {
  static const opening = 0.0; // frame 1: the empty tank
  static const offerings = 0.31; // frame 57: gravel down, rocks settled
  static const work = 0.37; // frame 68: first plants going in
  static const transformations = 0.46; // frame 84: the carpet filling in
  static const process = 0.63; // frame 115: water rising (from frame ~100)
  static const statement = 0.74; // frame 134: water near the top
  static const carePlans = 0.8; // frame 145: tank full
  static const shop = 0.82; // frame 149
  static const voices = 0.89; // frame 161: the first fish have arrived
  static const finale = 1.0; // frame 181: finished
}

double _sectionPad(BuildContext c) =>
    c.responsive(mobile: 72.0, tablet: 96.0, desktop: 128.0);

/// Desktop: sections are panels over the full-screen aquarium. Phones and
/// tablets: one column scrolling over the tank, which stays near the top.
bool _layered(BuildContext c) => c.isDesktop;

String _contactPath(ServiceCategory s, [String? message]) => Uri(
  path: '/contact',
  queryParameters: {'service': s.dbValue, 'message': ?message},
).toString();

void _getQuote(BuildContext context) => context.go(
  _contactPath(
    ServiceCategory.customAquascapeBuild,
    "Hi, I'd like a quote for aquarium installation and maintenance.",
  ),
);

// ===========================================================================

/// The homepage: one scroll over an aquarium that builds as it goes (see
/// [AquariumScene]). The order of sections, and the [_Build] stage each one
/// is tied to, are set here.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: sceneTheme(Theme.of(context)),
      child: AquariumScene(
        controller: _scroll,
        layered: _layered(context),
        // Ink and default text for the page, drawn over the aquarium.
        child: Material(
          type: MaterialType.transparency,
          child: InViewScope(
            child: SingleChildScrollView(
              controller: _scroll,
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AquariumBeat(progress: _Build.opening, child: _Opening()),
                  AquariumBeat(progress: _Build.offerings, child: _Offerings()),
                  AquariumBeat(progress: _Build.work, child: _SelectedWork()),
                  AquariumBeat(
                    progress: _Build.transformations,
                    child: _Transformations(),
                  ),
                  AquariumBeat(progress: _Build.process, child: _Process()),
                  AquariumBeat(progress: _Build.statement, child: _Statement()),
                  AquariumBeat(progress: _Build.carePlans, child: _CarePlans()),
                  AquariumBeat(progress: _Build.shop, child: _Shop()),
                  AquariumBeat(progress: _Build.voices, child: _Voices()),
                  AquariumBeat(progress: _Build.finale, child: _Finale()),
                  SiteFooter(),
                ],
              ),
            ),
          ),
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
    this.wide = false,
  });

  final String title;
  final String? eyebrow;
  final String? intro;
  final Widget? trailing;

  /// Room for [trailing] beside the title (a wide desktop panel).
  final bool wide;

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
    final layered = _layered(context);
    final body = Padding(
      padding: EdgeInsets.only(bottom: layered ? 32 : 40),
      child: trailing == null || context.isMobile || (layered && !wide)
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
    // Over the aquarium the panel itself enters.
    return layered ? body : Reveal(child: body);
  }
}

/// Phones and tablets: the space above and below a section, so that as its
/// heading reaches its reading place just under the tank, the section before
/// has scrolled clear above the tank, and the tank is in full view between
/// the two.
double _phoneGap(BuildContext context) {
  final stage = aquariumStageOf(context);
  final pad = _sectionPad(context);
  return stage == null ? pad : math.max(pad, stage.tank.height / 2 + 48);
}

/// Phones and tablets: a padded, width-capped section, its text over a small
/// shade as it passes over the tank.
class _Band extends StatelessWidget {
  const _Band({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const veil = 28.0;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: _phoneGap(context) - veil),
      child: SceneVeil(
        feather: veil,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: veil),
          child: ResponsiveContainer(child: child),
        ),
      ),
    );
  }
}

/// Phones and tablets: [eyebrow] just above the tank and [title] in the open
/// water inside the glass, with [below] directly under the stand. The tank
/// stays put while the page scrolls, so the two line up when this sits at
/// the tank's place on the screen: at the top of the page for the opening,
/// and once scrolled up for the finale.
class _TankComposition extends StatelessWidget {
  const _TankComposition({
    required this.stage,
    required this.eyebrow,
    required this.title,
    required this.below,
  });

  final AquariumStage stage;
  final Widget eyebrow;
  final Widget title;
  final Widget below;

  /// Room for the eyebrow above the glass.
  static const above = 36.0;

  @override
  Widget build(BuildContext context) {
    final tank = stage.tank;
    final water = stage.openWater.translate(0, above - tank.top);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: above + tank.height,
          child: Stack(
            children: [
              Positioned(left: water.left, top: 0, child: eyebrow),
              // Sized to fit by _inTankStyle. (Not a FittedBox: under one,
              // Flutter web reported the text far from where it is drawn,
              // which misleads screen readers.)
              Positioned(
                left: water.left,
                top: water.top,
                width: water.width,
                child: title,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SceneVeil(
          child: ResponsiveContainer(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: below,
            ),
          ),
        ),
      ],
    );
  }
}

/// A headline set inside the glass: the display serif, with a soft shadow
/// against the glass's highlights, made small enough for [text] to fit the
/// open water in [stage].
TextStyle? _inTankStyle(
  BuildContext context,
  String text,
  AquariumStage stage,
) {
  final base = Theme.of(context).textTheme.displaySmall?.copyWith(
    color: Colors.white,
    height: 1.08,
    shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 12)],
  );
  if (base == null) return null;
  final painter = TextPainter(
    text: TextSpan(text: text, style: base),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final water = stage.openWater;
  final fit = math.min(
    1.0,
    math.min(water.width / painter.width, water.height / painter.height),
  );
  painter.dispose();
  return base.copyWith(fontSize: (base.fontSize ?? 36) * fit * 0.98);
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
// 1. Opening: what ScaFolia is, beside the empty tank, with both actions
// ---------------------------------------------------------------------------

/// Eyebrow, headline, service line and both actions, rising in on the first
/// frame (as the HTML loader fades). Desktop: the left of the screen over a
/// shade, the tank open to the centre and right. Phones: below the tank.
class _Opening extends StatefulWidget {
  const _Opening();

  @override
  State<_Opening> createState() => _OpeningState();
}

class _OpeningState extends State<_Opening>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  Timer? _start;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.isAnimating || _c.isCompleted || _start != null) return;
    if (reduceMotion(context)) {
      _c.value = 1;
    } else {
      // Lets the HTML loader begin fading before the copy moves.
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
    final layered = _layered(context);
    final screen = MediaQuery.sizeOf(context);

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

    final line = _seg(0.1, 0.6);
    final headlineStyle =
        (layered
                ? (screen.width >= 1400 ? t.displayLarge : t.displayMedium)
                : t.displaySmall)
            ?.copyWith(color: Colors.white);

    final eyebrow = rise(
      _seg(0, 0.45),
      const _Eyebrow(heroEyebrow, color: _gold),
    );
    // The headline rises inside a clip: a masked line reveal. Break where
    // the phrase breathes instead of leaving "peace." alone on a line.
    final stage = layered ? null : aquariumStageOf(context);
    final headlineText = heroTitle.replaceFirst(' that', '\nthat');
    final headline = ClipRect(
      child: AnimatedBuilder(
        animation: line,
        builder: (context, child) => FractionalTranslation(
          translation: Offset(0, 1 - line.value),
          child: child,
        ),
        child: Text(
          headlineText,
          style: stage != null
              ? _inTankStyle(context, headlineText, stage)
              : headlineStyle,
        ),
      ),
    );
    final subtitle = rise(
      _seg(0.3, 0.75),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Text(
          heroSubtitle,
          style: (layered ? t.titleMedium : t.bodyLarge)?.copyWith(
            color: Colors.white.withValues(alpha: 0.86),
            height: 1.55,
          ),
        ),
      ),
    );
    final actions = rise(
      _seg(0.4, 0.9),
      Wrap(
        spacing: 20,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _PrimaryButton(
            label: primaryCtaLabel,
            onPressed: () =>
                context.go(_contactPath(ServiceCategory.customAquascapeBuild)),
          ),
          ArrowLink(
            label: 'Shop plants & supplies',
            color: Colors.white,
            onPressed: () => context.go('/catalog'),
          ),
        ],
      ),
    );

    if (stage != null) {
      // Phones and tablets: the headline in the empty tank, the rest just
      // under it, at the top of the page.
      return Padding(
        padding: EdgeInsets.only(
          top: math.max(0, stage.tank.top - _TankComposition.above),
          bottom: _phoneGap(context) - 28,
        ),
        child: _TankComposition(
          stage: stage,
          eyebrow: eyebrow,
          title: headline,
          below: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [subtitle, const SizedBox(height: 24), actions],
          ),
        ),
      );
    }

    final copy = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        eyebrow,
        const SizedBox(height: 16),
        headline,
        const SizedBox(height: 20),
        subtitle,
        const SizedBox(height: 28),
        actions,
      ],
    );

    // The visible page under the desktop app bar.
    final height = math.max(560.0, screen.height - kToolbarHeight);
    final margin = (screen.width * 0.04).clamp(40.0, 120.0);
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Darkens only the left, where the copy sits; the tank's centre
          // and right keep their light.
          const FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: 0.6,
            child: SceneShadeBox(from: SceneSide.left, strength: 0.9),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: margin),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: (screen.width * 0.42).clamp(440.0, 660.0),
                child: copy,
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

class _Offerings extends StatelessWidget {
  const _Offerings();

  @override
  Widget build(BuildContext context) {
    final layered = _layered(context);

    final list = Column(
      children: [
        for (var i = 0; i < _offerings.length; i++)
          layered
              ? _OfferingRow(index: i + 1, offering: _offerings[i])
              : Reveal(
                  delay: Duration(milliseconds: 70 * i),
                  child: _OfferingRow(index: i + 1, offering: _offerings[i]),
                ),
      ],
    );
    const heading = _Heading(
      eyebrow: 'What we create',
      title: 'Five ways to bring nature indoors',
      intro:
          'Every piece is planned around the space it lives in: the '
          'light it gets, the view it frames and the time you want '
          'to spend on it.',
    );

    if (layered) {
      // The list comes in from the right; the video waits on the left, so
      // the rocks settling in the middle stay in view.
      return SceneBand(
        side: SceneSide.right,
        width: 0.36,
        aside: const SideEnter(
          from: SceneSide.left,
          child: SizedBox(width: 200, child: _TankVideoPreview()),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [heading, list],
        ),
      );
    }

    final mobile = context.isMobile;
    return _Band(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading,
          if (mobile)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                list,
                const SizedBox(height: 40),
                const Center(
                  child: SizedBox(width: 260, child: _TankVideoPreview()),
                ),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: list),
                const SizedBox(width: 32),
                const Expanded(flex: 4, child: _TankVideoPreview()),
              ],
            ),
        ],
      ),
    );
  }
}

/// The tank video as a still poster with a play button. Playing it swaps in
/// the video with the browser's own controls (pause, sound, full screen).
class _TankVideoPreview extends ConsumerStatefulWidget {
  const _TankVideoPreview();

  @override
  ConsumerState<_TankVideoPreview> createState() => _TankVideoPreviewState();
}

class _TankVideoPreviewState extends ConsumerState<_TankVideoPreview> {
  bool _playing = false;

  static const _label = 'Cardinal tetras swimming past driftwood and Java fern';

  @override
  Widget build(BuildContext context) {
    final mediaUrl = ref.watch(mediaUrlProvider);
    final video = ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: AspectRatio(
        aspectRatio: 9 / 16,
        child: _playing
            ? SiteVideo(
                url: mediaUrl(SiteInfo.tankVideo),
                posterUrl: mediaUrl(SiteInfo.tankVideoPoster),
                semanticLabel: _label,
                controls: true,
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  LazyMedia(
                    placeholder: const ColoredBox(color: _ink),
                    child: AppNetworkImage(
                      url: mediaUrl(SiteInfo.tankVideoPoster),
                      placeholderColor: _ink,
                      semanticLabel: _label,
                    ),
                  ),
                  Center(
                    child: IconButton.filled(
                      tooltip: 'Play the tank video',
                      iconSize: 32,
                      style: IconButton.styleFrom(
                        backgroundColor: _gold,
                        foregroundColor: _ink,
                        minimumSize: const Size(64, 64),
                      ),
                      onPressed: () => setState(() => _playing = true),
                      icon: const Icon(Icons.play_arrow),
                    ),
                  ),
                ],
              ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        video,
        const SizedBox(height: 12),
        Text(
          'Driftwood, Java fern and cardinal tetras in one of our tanks.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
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
    final layered = _layered(context);

    Widget tile(int i, {required double ratio}) => layered
        ? _ProjectTile(project: withPhotos[i], ratio: ratio)
        : Reveal(
            delay: Duration(milliseconds: 120 * i),
            child: _ProjectTile(project: withPhotos[i], ratio: ratio),
          );

    final heading = _Heading(
      eyebrow: 'Selected work',
      title: 'Layouts we have grown',
      trailing: ArrowLink(
        label: 'See the full portfolio',
        onPressed: () => context.go('/portfolio'),
      ),
    );

    if (layered) {
      // One large project, then up to two side by side, in the left third.
      return SceneBand(
        side: SceneSide.left,
        width: 0.38,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading,
            _ProjectTile(project: withPhotos[0], ratio: 16 / 10, large: true),
            if (withPhotos.length > 1) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  for (var i = 1; i < withPhotos.length; i++) ...[
                    if (i > 1) const SizedBox(width: 16),
                    Expanded(child: tile(i, ratio: 4 / 3)),
                  ],
                  if (withPhotos.length == 2) const Spacer(),
                ],
              ),
            ],
          ],
        ),
      );
    }

    final wide = !context.isMobile;
    final Widget grid;
    if (wide && withPhotos.length >= 3) {
      grid = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 7,
            child: MaskReveal(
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [heading, grid],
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
/// Desktop: a wide, solid panel that fades in without moving, so the handles
/// are where the visitor expects when they reach for them.
class _Transformations extends ConsumerWidget {
  const _Transformations();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(transformationsProvider).value ?? const [];
    if (items.isEmpty) return const SizedBox.shrink();
    if (_layered(context)) {
      return const SceneBand(
        side: SceneSide.left,
        centred: true,
        width: 0.7,
        shade: SceneShade.surface,
        enter: false,
        child: Reveal(offset: 0, child: TransformationsSection()),
      );
    }
    return const _Band(child: Reveal(child: TransformationsSection()));
  }
}

// ---------------------------------------------------------------------------
// 4. Process: what working with them is like
// ---------------------------------------------------------------------------

/// The four steps as one scannable list. They only fade in: the water rising
/// behind them is this scene's movement.
class _Process extends StatelessWidget {
  const _Process();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    Widget step(int i) {
      final (title, text) = _steps[i];
      return Reveal(
        delay: Duration(milliseconds: 110 * i),
        offset: 0,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 28),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 56,
                child: Text(
                  '${i + 1}',
                  style: t.displaySmall?.copyWith(
                    color: scheme.primary,
                    height: 1,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: t.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(text, style: t.bodyMedium?.copyWith(height: 1.6)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Heading(
          eyebrow: 'How it works',
          title: 'From a photo of your space to a tank that thrives',
        ),
        for (var i = 0; i < _steps.length; i++) step(i),
      ],
    );

    if (_layered(context)) {
      return SceneBand(
        side: SceneSide.right,
        width: 0.34,
        enter: false,
        child: content,
      );
    }
    return _Band(child: content);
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
    final layered = _layered(context);

    // Desktop: the panel enters as a whole; phones keep the staggered lines.
    Widget reveal(int i, Widget child) => layered
        ? child
        : Reveal(
            delay: Duration(milliseconds: 100 * i),
            child: child,
          );

    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        reveal(0, const _Eyebrow('Our approach', color: _gold)),
        const SizedBox(height: 20),
        reveal(
          1,
          Text(
            'Nature, design, harmony.',
            style: (context.isMobile ? t.displaySmall : t.displayMedium)
                ?.copyWith(color: Colors.white),
          ),
        ),
        const SizedBox(height: 24),
        reveal(
          2,
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Text(
              'ScaFolia began with aquascaping: shaping stone, wood and plants '
              'into small landscapes under water. The same eye now goes into '
              'terrariums, paludariums and living walls. We choose hardy '
              'plants that suit your light, build with care for the animals '
              'that will live there, and stay on hand once it is set up.',
              style: t.bodyLarge?.copyWith(
                color: Colors.white.withValues(alpha: 0.86),
                height: 1.7,
              ),
            ),
          ),
        ),
        if (stats.isNotEmpty) ...[
          const SizedBox(height: 40),
          reveal(3, _Figures(stats.take(4).toList())),
        ],
        const SizedBox(height: 32),
        reveal(
          3,
          ArrowLink(
            label: 'About ScaFolia',
            color: _gold,
            onPressed: () => context.go('/about'),
          ),
        ),
      ],
    );

    Widget banner() => MaskReveal(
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

    if (layered) {
      // Words on the left, the brand artwork small on the far right: the
      // water rising through the middle stays in view.
      return SceneBand(
        side: SceneSide.left,
        width: 0.38,
        aside: SizedBox(width: 230, child: banner()),
        child: words,
      );
    }
    // Phones: the words alone, as before; tablets: the artwork beside them.
    return _Band(
      child: context.isMobile
          ? words
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 4, child: banner()),
                const SizedBox(width: 40),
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

/// Desktop: a wide, solid panel that holds still, for comparing prices and
/// features side by side.
class _CarePlans extends ConsumerWidget {
  const _CarePlans();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tiers = ref.watch(amcTiersProvider).value ?? const <AmcTier>[];
    if (tiers.isEmpty) return const SizedBox.shrink();
    final columns = context.responsive(mobile: 1, tablet: 2, desktop: 3);
    final shown = tiers.take(3).toList();
    final layered = _layered(context);

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(
          eyebrow: 'Care plans',
          title: 'Kept at its best, visit after visit',
          intro:
              'Planted tanks change every week. A care plan keeps the water '
              'healthy, the plants trimmed and the glass clear.',
          wide: true,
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
                    child: layered
                        ? _PlanCard(tier: shown[i])
                        : Reveal(
                            delay: Duration(milliseconds: 100 * i),
                            child: _PlanCard(tier: shown[i]),
                          ),
                  ),
              ],
            );
          },
        ),
      ],
    );

    if (layered) {
      return SceneBand(
        side: SceneSide.left,
        width: 0.64,
        shade: SceneShade.surface,
        enter: false,
        child: Reveal(offset: 0, child: content),
      );
    }
    return _Band(child: content);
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

/// Desktop: a lighter section on the right, after the solid plans panel.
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
    final layered = _layered(context);

    Widget reveal(Widget child, [int delay = 0]) => layered
        ? child
        : Reveal(
            delay: Duration(milliseconds: delay),
            child: child,
          );

    final content = Column(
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
          reveal(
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
          ),
        if (entries.isNotEmpty) ...[
          const SizedBox(height: 32),
          reveal(
            SizedBox(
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
            120,
          ),
        ],
      ],
    );

    if (layered) {
      return SceneBand(side: SceneSide.right, width: 0.46, child: content);
    }
    return _Band(child: content);
  }
}

// ---------------------------------------------------------------------------
// 8. Voices: reviews
// ---------------------------------------------------------------------------

/// Quotes set quietly to one side, open water and the arriving fish beside.
class _Voices extends ConsumerWidget {
  const _Voices();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviews = ref.watch(approvedReviewsProvider).value ?? const [];
    if (reviews.isEmpty) return const SizedBox.shrink();
    final allSample = reviews.every((r) => r.isSample);
    final layered = _layered(context);

    final content = Column(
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
        ReviewCarousel(
          reviews: reviews.take(6).toList(),
          viewportFraction: layered || context.isMobile ? 1 : 0.6,
          height: 250,
          itemBuilder: (context, r) => _QuietReview(r),
        ),
      ],
    );

    if (layered) {
      return SceneBand(side: SceneSide.left, width: 0.34, child: content);
    }
    return _Band(child: Reveal(child: content));
  }
}

/// One review as plain type: the words first, then who said them.
class _QuietReview extends StatelessWidget {
  const _QuietReview(this.review);
  final Review review;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StarRating(
                rating: review.rating.toDouble(),
                size: 16,
                color: _gold,
              ),
              const Spacer(),
              if (review.isSample)
                const SampleLabel(text: 'Sample review', onDark: true),
            ],
          ),
          const SizedBox(height: 14),
          Flexible(
            child: Text(
              '“${review.comment}”',
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style: t.headlineSmall?.copyWith(
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${review.clientName} · ${review.locationCity}',
            style: t.titleSmall,
          ),
          Text(
            review.serviceTag,
            style: t.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.7),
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

/// The finished aquarium held behind the invitation. "Get a Quote" opens the
/// same form as "Plan your aquascape", so it is the one main action here.
class _Finale extends ConsumerWidget {
  const _Finale();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final layered = _layered(context);
    final mobile = context.isMobile;
    final align = layered ? TextAlign.center : TextAlign.start;

    final paragraph = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Text(
        'Send a photo of the corner, wall or desk you have in '
        'mind. We will suggest a layout, plants and a care plan, '
        'with no obligation.',
        textAlign: align,
        style: t.bodyLarge?.copyWith(
          color: Colors.white.withValues(alpha: 0.88),
          height: 1.6,
        ),
      ),
    );
    final buttons = Wrap(
      spacing: 16,
      runSpacing: 12,
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _PrimaryButton(label: quoteLabel, onPressed: () => _getQuote(context)),
        ArrowLink(
          label: 'Or chat on WhatsApp',
          color: Colors.white,
          onPressed: () => _openWhatsApp(context, ref),
        ),
      ],
    );
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: layered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        const _Eyebrow(finaleEyebrow, color: _gold),
        const SizedBox(height: 16),
        Text(
          finaleTitle,
          textAlign: align,
          style: (mobile ? t.displaySmall : t.displayMedium)?.copyWith(
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 16),
        paragraph,
        const SizedBox(height: 32),
        buttons,
      ],
    );

    final stage = layered ? null : aquariumStageOf(context);
    if (stage != null) {
      // Phones and tablets: the title in the finished tank, the invitation
      // and the button just under it, as the opening was.
      return Padding(
        padding: EdgeInsets.only(
          top: _phoneGap(context) - _TankComposition.above,
          bottom: mobile ? 36 : 68,
        ),
        child: _TankComposition(
          stage: stage,
          eyebrow: const _Eyebrow(finaleEyebrow, color: _gold),
          title: Text(
            finaleTitle.replaceFirst(' space', '\nspace'),
            style: _inTankStyle(
              context,
              finaleTitle.replaceFirst(' space', '\nspace'),
              stage,
            ),
          ),
          below: Reveal(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [paragraph, const SizedBox(height: 24), buttons],
            ),
          ),
        ),
      );
    }

    // A full screen: the finished tank above, the words over a shade at the
    // foot, where the stand and substrate are.
    return Container(
      constraints: BoxConstraints(
        minHeight: MediaQuery.sizeOf(context).height - kToolbarHeight,
      ),
      alignment: Alignment.bottomCenter,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.4, 0.78, 1],
          colors: [Color(0x00010206), Color(0x8C010206), Color(0xE6010206)],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(32, 0, 32, 72),
      child: Reveal(child: content),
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
