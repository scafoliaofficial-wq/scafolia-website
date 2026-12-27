import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/text/site_text_entries.dart';

/// Source of every file that visitors can reach.
Map<String, String> publicSources() => {
  for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
    if (f.path.replaceAll(r'\', '/') case final path
        when path.endsWith('.dart') &&
            !path.contains('/admin/') &&
            !path.contains('admin_') &&
            !path.contains('/text/') &&
            !path.contains('/media/') &&
            !path.endsWith('deferred_screen.dart'))
      path: f.readAsStringSync(),
};

void main() {
  test('every key in the code exists, and every entry is used', () {
    final source = publicSources().values.join('\n');
    final literals = RegExp(
      r"'([a-z0-9_]+(?:\.(?:[a-z0-9_]|\$\{[^}]*\}|\$[a-zA-Z_]+)+)+)'",
    ).allMatches(source).map((m) => m[1]!).toSet();
    final used = <String>{};
    for (final l in literals) {
      final pattern = RegExp(
        '^${l.split(RegExp(r'\$\{[^}]*\}|\$[a-zA-Z_]+')).map(RegExp.escape).join('[a-z0-9_-]+')}\$',
      );
      used.addAll(siteTextByKey.keys.where(pattern.hasMatch));
    }
    expect(siteTextByKey.keys.toSet().difference(used), isEmpty);

    final direct = RegExp(r"\btx(?:OrNull)?\(\s*'([^'$]+)'")
        .allMatches(source)
        .map((m) => m[1]!)
        .toSet();
    expect(direct.difference(siteTextByKey.keys.toSet()), isEmpty);
  });

  test('public pages contain no hard-coded wording', () {
    final wording = RegExp(
      r"(?:\bText\(|\b(?:label|labelText|hintText|tooltip|title|eyebrow|intro|"
      r"message|text|semanticLabel|hint|barrierLabel):)\s*(?:const\s+)?"
      r"""['"][^'"$]*[A-Za-z]{2,}""",
    );
    for (final MapEntry(:key, :value) in publicSources().entries) {
      final found = wording
          .allMatches(value)
          .map((m) => m[0]!)
          .where((m) => !m.contains("'Admin"));
      expect(found, isEmpty, reason: key);
    }
  });
}
