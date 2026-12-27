import 'dart:async';

import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'callback_sheet.dart';
import 'visitor_memory.dart';

/// Time spent on the site before the visitor form opens.
const visitorPromptDelay = Duration(minutes: 1);

/// How long a visitor who closed the form is left alone.
const visitorPromptPause = Duration(days: 7);

const _tick = Duration(seconds: 5);

/// Knows whether a pop-up is open in the navigator it observes.
class PopupWatcher extends NavigatorObserver {
  Route<dynamic>? _top;

  bool get isOpen => _top is PopupRoute && _top!.isActive;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _top = route;
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _top = previousRoute;
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _top = previousRoute;
}

/// Invites visitors to leave their details once they have looked around for
/// [visitorPromptDelay]. It waits while they are typing or have a pop-up open,
/// stays away from the contact page (which has its own form), and does not
/// return for [visitorPromptPause] once shown, or ever once details were sent.
class VisitorPrompt extends ConsumerStatefulWidget {
  const VisitorPrompt({
    super.key,
    required this.location,
    required this.child,
    this.popups,
  });

  final String location;
  final Widget child;

  /// Watches pop-ups opened inside the page area.
  final PopupWatcher? popups;

  @override
  ConsumerState<VisitorPrompt> createState() => _VisitorPromptState();
}

class _VisitorPromptState extends ConsumerState<VisitorPrompt> {
  Timer? _timer;
  Duration _seen = Duration.zero;

  @override
  void initState() {
    super.initState();
    if (ref.read(visitorMemoryProvider).mayAsk(visitorPromptPause)) {
      _timer = Timer.periodic(_tick, (_) => _onTick());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  bool get _busy {
    final focus = FocusManager.instance.primaryFocus?.context;
    return widget.location == '/contact' ||
        (widget.popups?.isOpen ?? false) ||
        !(ModalRoute.of(context)?.isCurrent ?? true) ||
        focus?.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  void _onTick() {
    // Time in a background tab does not count.
    final life = SchedulerBinding.instance.lifecycleState;
    if (life != null &&
        life != AppLifecycleState.resumed &&
        life != AppLifecycleState.inactive) {
      return;
    }
    _seen += _tick;
    if (_seen < visitorPromptDelay || _busy) return;
    _timer?.cancel();
    // Asked again here: they may have sent another form in the meantime.
    final memory = ref.read(visitorMemoryProvider);
    if (!memory.mayAsk(visitorPromptPause)) return;
    memory.markShown();
    showCallbackSheet(context, visitor: true);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
