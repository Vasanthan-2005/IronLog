import 'package:flutter/widgets.dart';

/// Disposes the controllers of a dialog once it has left the screen.
///
/// `showDialog` completes when the dialog starts to close. Disposing right after
/// it breaks the fields that are still fading out, and with them the whole page.
class DisposeWithDialog extends StatefulWidget {
  const DisposeWithDialog({
    super.key,
    required this.notifiers,
    required this.child,
  });

  final List<ChangeNotifier> notifiers;
  final Widget child;

  @override
  State<DisposeWithDialog> createState() => _DisposeWithDialogState();
}

class _DisposeWithDialogState extends State<DisposeWithDialog> {
  @override
  void dispose() {
    for (final notifier in widget.notifiers) {
      notifier.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
