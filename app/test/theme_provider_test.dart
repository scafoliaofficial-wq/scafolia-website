import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/theme/theme_config.dart';
import 'package:goldfish_aquarium/features/theme/theme_provider.dart';
import 'package:goldfish_aquarium/features/theme/theme_repository.dart';

Map<String, dynamic> row(String name, String primary) => {
  'id': 1,
  'theme_name': name,
  'primary_color': primary,
  'primary_hover': '#000000',
  'accent_color': '#F59E0B',
  'surface_color': '#FFFFFF',
  'background_color': '#F8FAFC',
  'text_primary': '#0F172A',
};

void main() {
  test(
    'emits initial theme, then realtime updates, ignoring bad rows',
    () async {
      final controller = StreamController<Map<String, dynamic>>();
      addTearDown(controller.close);

      final container = ProviderContainer(
        overrides: [
          themeRepositoryProvider.overrideWithValue(
            ThemeRepository(() async => row('Ocean', '#0284C7')),
          ),
          themeChangesProvider.overrideWithValue(controller.stream),
        ],
      );
      addTearDown(container.dispose);

      final seen = <String>[];
      container.listen<AsyncValue<ThemeConfig>>(
        themeConfigProvider,
        (_, next) => next.whenData((c) => seen.add(c.themeName)),
        fireImmediately: true,
      );

      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(seen, ['Ocean']);

      controller.add(row('Koi', '#DC2626'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(seen, ['Ocean', 'Koi']);

      controller.add({'theme_name': 'Broken'}); // malformed: ignored
      controller.addError(Exception('socket closed')); // logged, not fatal
      controller.add(row('Forest', '#16A34A'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(seen, ['Ocean', 'Koi', 'Forest']);
    },
  );

  test('starts with the fallback when the initial load fails', () async {
    final container = ProviderContainer(
      overrides: [
        themeRepositoryProvider.overrideWithValue(
          ThemeRepository(() async => throw Exception('x')),
        ),
        themeChangesProvider.overrideWithValue(const Stream.empty()),
      ],
    );
    addTearDown(container.dispose);

    // Riverpod 3 pauses providers with no listener, so keep one alive.
    final sub = container.listen(themeConfigProvider, (_, _) {});
    addTearDown(sub.close);

    final first = await container.read(themeConfigProvider.future);
    expect(first, ThemeConfig.fallback);
  });
}
