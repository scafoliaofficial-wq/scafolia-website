import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'site_text_entries.dart';

/// Every word on the public site goes through here: the original wording is
/// listed in site_text_entries.dart, and the admin's changes (table
/// `site_text`, edited at /admin/cms/text) replace it.
class SiteText extends ChangeNotifier {
  SiteText();

  Map<String, String> _changes = const {};

  /// The admin's wording, by key. Texts left as they were are not in it.
  Map<String, String> get changes => _changes;

  /// Puts [changes] on the site. Keys this version does not know are ignored.
  void apply(Map<String, String> changes) {
    final known = {
      for (final e in changes.entries)
        if (siteTextByKey.containsKey(e.key)) e.key: e.value,
    };
    if (mapEquals(known, _changes)) return;
    _changes = Map.unmodifiable(known);
    notifyListeners();
  }

  String operator [](String key) {
    final entry = siteTextByKey[key];
    assert(entry != null, 'Unknown site text "$key"');
    return _changes[key] ?? entry?.original ?? '';
  }

  /// Whether [key] still has its original wording.
  bool isOriginal(String key) => !_changes.containsKey(key);
}

/// The wording the site is showing now.
final siteText = SiteText();

/// The current wording for [key]. Each `{name}` in it is replaced by the value
/// of `name` in [values].
String tx(String key, [Map<String, Object> values = const {}]) {
  final text = siteText[key];
  if (values.isEmpty) return text;
  return text.replaceAllMapped(
    RegExp(r'\{(\w+)\}'),
    (m) => '${values[m[1]] ?? m[0]}',
  );
}

/// Like [tx], but null when the admin has emptied the text.
String? txOrNull(String key) {
  final text = tx(key).trim();
  return text.isEmpty ? null : text;
}

/// Redraws everything below it when the wording changes, keeping what people
/// have typed and where they have scrolled.
class SiteTextScope extends StatefulWidget {
  const SiteTextScope({super.key, required this.child});
  final Widget child;

  @override
  State<SiteTextScope> createState() => _SiteTextScopeState();
}

class _SiteTextScopeState extends State<SiteTextScope> {
  @override
  void initState() {
    super.initState();
    siteText.addListener(_redraw);
  }

  @override
  void dispose() {
    siteText.removeListener(_redraw);
    super.dispose();
  }

  // tx() is a plain function, so it also works in validators and labels that
  // have no BuildContext. The price is that widgets do not subscribe to it one
  // by one; a change (rare) redraws them all instead.
  void _redraw() {
    void visit(Element e) {
      e.markNeedsBuild();
      e.visitChildren(visit);
    }

    (context as Element).visitChildren(visit);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
