import 'package:material_ui/material_ui.dart';

import '../shared/state_views.dart';

/// A Dart `deferred` library that is downloaded the first time it is needed.
/// After one successful load it is ready at once; after a failed one it can
/// be tried again.
class DeferredLibrary {
  DeferredLibrary(this._load);

  final Future<void> Function() _load;
  Future<void>? _pending;
  bool _loaded = false;

  bool get isLoaded => _loaded;

  Future<void> ensureLoaded() => _pending ??= _load().then(
    (_) => _loaded = true,
    onError: (Object e, StackTrace st) {
      _pending = null; // allow a retry
      throw e;
    },
  );
}

/// Shows [builder]'s widget once [library] is loaded. While it downloads there
/// is a spinner; if the download fails there is a message with a Retry button.
/// Call [builder] only through the library's prefix, e.g.
/// `() => admin.buildAdminScreen(...)`, so the code stays in the deferred part.
class DeferredScreen extends StatefulWidget {
  const DeferredScreen({
    super.key,
    required this.library,
    required this.builder,
  });

  final DeferredLibrary library;
  final Widget Function() builder;

  @override
  State<DeferredScreen> createState() => _DeferredScreenState();
}

class _DeferredScreenState extends State<DeferredScreen> {
  Future<void>? _future;

  @override
  void initState() {
    super.initState();
    if (!widget.library.isLoaded) _future = widget.library.ensureLoaded();
  }

  void _retry() => setState(() {
    _future = widget.library.ensureLoaded();
  });

  @override
  Widget build(BuildContext context) {
    if (widget.library.isLoaded) return widget.builder();
    return FutureBuilder<void>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            body: ErrorView(
              message: 'Could not load this page. Check your connection.',
              onRetry: _retry,
            ),
          );
        }
        if (snap.connectionState == ConnectionState.done ||
            widget.library.isLoaded) {
          return widget.builder();
        }
        return const Scaffold(body: LoadingView());
      },
    );
  }
}
