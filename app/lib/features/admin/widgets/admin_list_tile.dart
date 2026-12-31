import 'package:material_ui/material_ui.dart';

import '../../../core/responsive.dart';

/// A list row with several buttons. They sit beside the text when there is
/// room, and on their own line below it on a phone.
class AdminListTile extends StatelessWidget {
  const AdminListTile({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    required this.actions,
  });

  final Widget? leading;
  final Widget title;
  final Widget? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 560;
        // Full-size tap areas with a gap, so a finger does not hit Delete
        // instead of Edit. Some tablets count as computers and get less.
        final buttons = IconButtonTheme(
          data: IconButtonThemeData(
            style: IconButton.styleFrom(
              minimumSize: const Size.square(48),
              visualDensity: VisualDensity.standard,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: actions,
          ),
        );
        final tile = ListTile(
          leading: leading,
          title: title,
          subtitle: subtitle,
          trailing: wide ? buttons : null,
        );
        if (wide) return tile;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            tile,
            Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 4),
              child: buttons,
            ),
          ],
        );
      },
    );
  }
}

/// Form fields followed by small buttons: beside them, or below on a phone.
class FieldsWithActions extends StatelessWidget {
  const FieldsWithActions({
    super.key,
    required this.fields,
    required this.actions,
  });

  final Widget fields;
  final List<Widget> actions;

  // Asks for the screen, not the space: dialogs cannot hold a LayoutBuilder.
  @override
  Widget build(BuildContext context) {
    if (!context.isMobile) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: fields),
          ...actions,
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        fields,
        Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
      ],
    );
  }
}
