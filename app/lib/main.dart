import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/env.dart';
import 'core/router.dart';
import 'core/site_info.dart';
import 'core/text/site_text_repository.dart';
import 'core/touch_text_menu.dart';
import 'features/cms/cms_repository.dart';
import 'features/theme/build_theme.dart';
import 'core/text/site_text.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // /catalog instead of /#/catalog, so search engines and the sitemap can see
  // each page. Needs the host to serve index.html for unknown paths.
  if (kIsWeb) usePathUrlStrategy();
  await useTouchTextMenu();

  // Throws a clear StateError if --dart-define values are missing.
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseAnonKey,
  );

  // The admin's wording, before the first frame so visitors never see the
  // original text change under them. A slow connection does not hold the page
  // up: the wording is then swapped in when it arrives.
  final container = ProviderContainer();
  // The home page's photo or video is asked for at the same time.
  final hero = container.read(homeHeroProvider.future);
  await Future.wait([
    loadSiteText(container.read(siteTextRepositoryProvider)),
    hero,
  ]).timeout(const Duration(milliseconds: 1500), onTimeout: () => const []);

  runApp(
    UncontrolledProviderScope(container: container, child: const GoldfishApp()),
  );
}

final _theme = buildSiteTheme();

class GoldfishApp extends ConsumerWidget {
  const GoldfishApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: SiteInfo.name,
      theme: _theme,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => SiteTextScope(child: child!),
    );
  }
}
