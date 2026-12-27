import 'package:material_ui/material_ui.dart';

import '../catalog_models.dart';
import '../../../core/text/site_text.dart';

/// Label, icon and colors for each stock state. Fixed semantic colors (not the
/// editable brand theme) so green/amber/red always mean the same thing, with
/// light text on dark tints for readable contrast.
class StockBadgeStyle {
  const StockBadgeStyle(
    this.label,
    this.icon,
    this.background,
    this.foreground,
  );

  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;

  static StockBadgeStyle of(StockStatus status) => switch (status) {
    StockStatus.inStock => StockBadgeStyle(
      tx('stock.in'),
      Icons.check_circle,
      Color(0xFF1B2E1B),
      Color(0xFFA9DB9B),
    ),
    StockStatus.lowStock => StockBadgeStyle(
      tx('stock.low'),
      Icons.warning_amber_rounded,
      Color(0xFF38290D),
      Color(0xFFF3CC7C),
    ),
    StockStatus.outOfStock => StockBadgeStyle(
      tx('stock.out'),
      Icons.cancel,
      Color(0xFF3A1A18),
      Color(0xFFF4ADA6),
    ),
  };
}

/// Small pill showing availability. Uses an icon plus text, so it does not
/// rely on color alone.
class StockBadge extends StatelessWidget {
  const StockBadge({super.key, required this.status});

  final StockStatus status;

  @override
  Widget build(BuildContext context) {
    final s = StockBadgeStyle.of(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: s.background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(s.icon, size: 14, color: s.foreground),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              s.label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: s.foreground,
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
