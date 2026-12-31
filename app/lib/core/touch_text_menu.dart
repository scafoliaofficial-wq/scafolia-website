import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the app's own text menu on phones and tablets. By default Flutter
/// leaves that menu to the browser, which does not offer one there, because it
/// cannot see the text drawn on the page. On a computer the browser's
/// right-click menu works, so it stays.
Future<void> useTouchTextMenu() async {
  final touch =
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  if (!kIsWeb || !touch) return;
  await BrowserContextMenu.disableContextMenu();
}

/// The `contextMenuBuilder` for every text field: only the buttons that work
/// in a browser. Flutter would add Share, Look Up and Search Web, which do
/// nothing there.
Widget touchTextMenu(BuildContext context, EditableTextState field) =>
    AdaptiveTextSelectionToolbar.buttonItems(
      anchors: field.contextMenuAnchors,
      buttonItems: [
        for (final item in field.contextMenuButtonItems)
          if (const {
            ContextMenuButtonType.cut,
            ContextMenuButtonType.copy,
            ContextMenuButtonType.paste,
            ContextMenuButtonType.selectAll,
          }.contains(item.type))
            item,
      ],
    );
