import 'package:flutter/widgets.dart';

/// Makes Android's back button close the sheet or overlay a page draws itself
/// instead of leaving the page.
///
/// While [open] is false back works as usual. While it is true back calls
/// [onClose]; a null [onClose] keeps the sheet up, for one that is saving.
class TdSheetScope extends StatelessWidget {
  const TdSheetScope({
    super.key,
    required this.open,
    required this.onClose,
    required this.child,
  });

  final bool open;
  final VoidCallback? onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !open,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) onClose?.call();
    },
    child: child,
  );
}
