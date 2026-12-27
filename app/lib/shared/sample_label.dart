import 'package:material_ui/material_ui.dart';

import '../core/text/site_text.dart';

/// Small "Sample" tag on demo content (rows with `is_sample = true`, loaded by
/// supabase/demo_content.sql), so invented products, prices, reviews, figures
/// and projects are never presented as real. Remove the sample rows with
/// supabase/remove_demo_content.sql and the tags disappear with them.
class SampleLabel extends StatelessWidget {
  const SampleLabel({super.key, required this.text, this.onDark = false});

  final String text;

  /// Use light-on-dark colors (for photos and dark sections).
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = onDark ? const Color(0xCC000000) : scheme.tertiaryContainer;
    final fg = onDark ? const Color(0xFFFFFFFF) : scheme.onTertiaryContainer;
    return Semantics(
      label: tx('sample.announce', {'label': text}),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          text.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: fg,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
          ),
        ),
      ),
    );
  }
}
