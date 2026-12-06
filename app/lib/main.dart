import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/env.dart';
import 'core/router.dart';
import 'features/theme/build_theme.dart';
import 'features/theme/theme_config.dart';
import 'features/theme/theme_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // /catalog instead of /#/catalog, so search engines and the sitemap can see
  // each page. Needs the host to serve index.html for unknown paths.
  if (kIsWeb) usePathUrlStrategy();

  // Throws a clear StateError if --dart-define values are missing.
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseAnonKey,
  );

  runApp(const ProviderScope(child: GoldfishApp()));
}

class GoldfishApp extends ConsumerWidget {
  const GoldfishApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Fallback palette until the first load; the last good theme on errors.
    final config = ref.watch(themeConfigProvider).value ?? ThemeConfig.fallback;
    return MaterialApp.router(
      title: 'ScaFolia',
      theme: buildThemeDataSafe(config),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
