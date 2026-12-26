import 'package:material_ui/material_ui.dart';

/// Icon for a trust badge. Badges are free text set by the admin, so match on
/// keywords; anything unrecognized gets a generic "verified" icon and still
/// shows its text.
IconData trustBadgeIcon(String label) {
  final t = label.toLowerCase();
  if (t.contains('quarantin')) return Icons.health_and_safety_outlined;
  if (t.contains('captive') || t.contains('bred')) return Icons.eco_outlined;
  if (t.contains('import')) return Icons.flight_land_outlined;
  return Icons.verified_outlined;
}

/// Pill for a quality/provenance label such as "Captive-Bred". A quiet gold
/// outline, so it supports the name and price instead of outshouting them.
class TrustBadgeChip extends StatelessWidget {
  const TrustBadgeChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.40)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(trustBadgeIcon(label), size: 14, color: scheme.primaryContainer),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: scheme.primaryContainer,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A wrapping row of [TrustBadgeChip]s. Renders nothing for an empty list.
class TrustBadgeRow extends StatelessWidget {
  const TrustBadgeRow({super.key, required this.badges});

  final List<String> badges;

  @override
  Widget build(BuildContext context) {
    final shown = badges
        .map((b) => b.trim())
        .where((b) => b.isNotEmpty)
        .toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [for (final b in shown) TrustBadgeChip(label: b)],
    );
  }
}
