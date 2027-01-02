import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/media/media_url.dart';
import '../../core/responsive.dart';
import '../../core/text/site_text.dart';
import '../../shared/app_network_image.dart';
import '../../shared/motion.dart';
import '../site/page_layout.dart' show PrimaryButton;
import '../theme/build_theme.dart';
import 'campaign.dart';
import 'campaign_providers.dart';

/// "30 days left", or "Ends today" on the last day.
String daysLeftText(Campaign c, DateTime now) {
  final days = (c.endsAt.difference(now).inMinutes / (24 * 60)).ceil();
  return days <= 1
      ? tx('campaign.last_day')
      : tx('campaign.days_left', {'days': days});
}

/// The bottom right corner of every public page: [chat] (the WhatsApp button),
/// and above it the campaign's hanging tag. Tapping the tag opens a card with
/// the details. On the home page a campaign may also open as a pop-up here,
/// once per visitor.
class CampaignSlot extends ConsumerStatefulWidget {
  const CampaignSlot({super.key, required this.location, required this.chat});

  final String location;
  final Widget chat;

  @override
  ConsumerState<CampaignSlot> createState() => _CampaignSlotState();
}

class _CampaignSlotState extends ConsumerState<CampaignSlot> {
  bool _open = false;

  @override
  void didUpdateWidget(CampaignSlot old) {
    super.didUpdateWidget(old);
    if (old.location != widget.location) _open = false;
  }

  void _close(Campaign c, CampaignSpot s) =>
      ref.read(campaignMemoryProvider.notifier).close(c, s);

  Widget? _campaign(BuildContext context) {
    // Out of the way while the on-screen keyboard is up.
    if (MediaQuery.viewInsetsOf(context).bottom > 0) return null;
    final popup = widget.location == '/'
        ? ref.watch(popupCampaignProvider)
        : null;
    if (popup != null) {
      return _CampaignCard(
        key: const Key('campaign-popup'),
        campaign: popup,
        onClose: () => _close(popup, CampaignSpot.popup),
        onGo: () => _close(popup, CampaignSpot.popup),
      );
    }
    final tag = ref.watch(tagCampaignProvider);
    // Nothing to announce on the campaign's own page.
    if (tag == null || widget.location == tag.path) return null;
    if (!_open) {
      return _HangingTag(
        campaign: tag,
        onTap: () => setState(() => _open = true),
      );
    }
    return _CampaignCard(
      key: const Key('campaign-card'),
      campaign: tag,
      detailed: true,
      onClose: () => setState(() => _open = false),
      onGo: () => setState(() => _open = false),
      onHide: () {
        setState(() => _open = false);
        _close(tag, CampaignSpot.tag);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final campaign = _campaign(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (campaign != null) ...[campaign, const SizedBox(height: 12)],
        widget.chat,
      ],
    );
  }
}

/// A paper tag on a gold string. It swings for a moment when it appears and
/// now and then after that, unless the visitor asked for reduced motion.
class _HangingTag extends ConsumerStatefulWidget {
  const _HangingTag({required this.campaign, required this.onTap});
  final Campaign campaign;
  final VoidCallback onTap;

  @override
  ConsumerState<_HangingTag> createState() => _HangingTagState();
}

class _HangingTagState extends ConsumerState<_HangingTag>
    with SingleTickerProviderStateMixin {
  late final _swing = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  Timer? _again;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _again?.cancel();
    if (reduceMotion(context)) {
      _swing.value = 1;
      return;
    }
    if (!_swing.isCompleted) _swing.forward();
    _again = Timer.periodic(
      const Duration(seconds: 12),
      (_) => _swing.forward(from: 0),
    );
  }

  @override
  void dispose() {
    _again?.cancel();
    _swing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF1A1C17);
    final t = Theme.of(context).textTheme;
    final small = context.isMobile;
    final c = widget.campaign;
    final hint = tx('campaign.tag_hint');

    final tag = Material(
      color: SiteColors.text,
      elevation: 6,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(30),
        bottom: Radius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('campaign-tag'),
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 7, 6, 9),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 11,
                height: 11,
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  color: SiteColors.background,
                  shape: BoxShape.circle,
                  border: Border.all(color: SiteColors.primary, width: 2),
                ),
              ),
              if (!small) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: SizedBox(
                    height: 58,
                    width: double.infinity,
                    child: AppNetworkImage(
                      url: ref.watch(mediaUrlProvider)(c.imagePath),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
              Text(
                c.tagText,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: t.headlineSmall?.copyWith(
                  color: ink,
                  fontSize: small ? 19 : 23,
                  height: 1,
                  fontFeatures: const [FontFeature.liningFigures()],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                hint,
                textAlign: TextAlign.center,
                style: t.bodySmall?.copyWith(color: ink, height: 1.2),
              ),
            ],
          ),
        ),
      ),
    );

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _swing,
        builder: (context, child) {
          // Four swings, each smaller than the last.
          final v = _swing.value;
          return Transform.rotate(
            alignment: Alignment.topCenter,
            angle: 0.09 * (1 - v) * math.sin(v * 4 * 2 * math.pi),
            child: child,
          );
        },
        child: Semantics(
          button: true,
          label: '${c.tagText}. $hint',
          excludeSemantics: true,
          onTap: widget.onTap,
          child: SizedBox(
            width: small ? 80 : 116,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Padding(padding: const EdgeInsets.only(top: 30), child: tag),
                const IgnorePointer(
                  child: SizedBox(
                    width: 2,
                    height: 41,
                    child: ColoredBox(color: SiteColors.primary),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The opened tag, or the home page pop-up.
class _CampaignCard extends ConsumerWidget {
  const _CampaignCard({
    super.key,
    required this.campaign,
    required this.onClose,
    required this.onGo,
    this.onHide,
    this.detailed = false,
  });

  final Campaign campaign;
  final VoidCallback onClose;

  /// Called before going to the campaign's page.
  final VoidCallback onGo;
  final VoidCallback? onHide;

  /// Opened by the visitor: shows the text too, and takes the focus.
  final bool detailed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final t = theme.textTheme;
    final c = campaign;
    final screen = MediaQuery.sizeOf(context);
    final gold = t.bodyMedium?.copyWith(
      color: SiteColors.primaryContainer,
      fontWeight: FontWeight.w500,
    );
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onClose},
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: math.min(340, screen.width - 32),
          // Room for the header and the chat button.
          maxHeight: math.max(160, screen.height - 180),
        ),
        child: Material(
          color: theme.colorScheme.surfaceContainerHigh,
          elevation: 10,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          child: Semantics(
            container: true,
            label: tx('a11y.campaign'),
            child: Stack(
              children: [
                SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 120,
                        width: double.infinity,
                        child: AppNetworkImage(
                          url: ref.watch(mediaUrlProvider)(c.imagePath),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.title, style: t.headlineMedium),
                            if (detailed && c.body.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                c.body,
                                style: t.bodyMedium?.copyWith(height: 1.5),
                              ),
                            ],
                            if (c.offerLine.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Text(c.offerLine, style: gold),
                            ],
                            if (detailed)
                              Text(
                                daysLeftText(
                                  c,
                                  ref.watch(campaignClockProvider)(),
                                ),
                                style: gold,
                              ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 12,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                PrimaryButton(
                                  label: c.button,
                                  onPressed: () {
                                    final router = GoRouter.of(context);
                                    onGo();
                                    router.go(c.path);
                                  },
                                ),
                                if (onHide != null)
                                  TextButton(
                                    key: const Key('campaign-hide'),
                                    onPressed: onHide,
                                    child: Text(tx('campaign.hide')),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: IconButton(
                    key: const Key('campaign-close'),
                    autofocus: detailed,
                    tooltip: tx('campaign.close'),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xB3010206),
                      foregroundColor: Colors.white,
                      minimumSize: const Size.square(44),
                    ),
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: onClose,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
