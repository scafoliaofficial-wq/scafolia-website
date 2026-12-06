import 'package:material_ui/material_ui.dart';

/// An error shown under a form. It is a live region, so a screen reader
/// reads it out as soon as it appears instead of waiting to be found.
class FormErrorText extends StatelessWidget {
  const FormErrorText(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Text(
        message,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    );
  }
}
