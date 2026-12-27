import 'package:material_ui/material_ui.dart';

import '../core/text/site_text.dart';

/// Centered spinner for pages that are loading.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          if (message != null) ...[const SizedBox(height: 16), Text(message!)],
        ],
      ),
    );
  }
}

/// Friendly failure state with an optional retry button.
///
/// Never shows raw exception text to visitors: pass a human [message].
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, this.message, this.onRetry});

  /// A general message when null.
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return _StateMessage(
      icon: Icons.error_outline,
      iconColor: Theme.of(context).colorScheme.error,
      message: message ?? tx('general.error'),
      action: onRetry == null
          ? null
          : FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(tx('general.retry')),
            ),
    );
  }
}

/// "Nothing here yet" state, e.g. an empty catalog or filter with no matches.
class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    this.message,
    this.icon = Icons.inbox_outlined,
    this.action,
  });

  /// A general message when null.
  final String? message;
  final IconData icon;

  /// Optional button, e.g. "Clear filters".
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return _StateMessage(
      icon: icon,
      iconColor: Theme.of(context).colorScheme.outline,
      message: message ?? tx('general.empty'),
      action: action,
    );
  }
}

class _StateMessage extends StatelessWidget {
  const _StateMessage({
    required this.icon,
    required this.iconColor,
    required this.message,
    this.action,
  });

  final IconData icon;
  final Color iconColor;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    // Scrolls instead of overflowing when the space it is given is small.
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: iconColor),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
