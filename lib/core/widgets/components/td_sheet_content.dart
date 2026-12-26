// ignore_for_file: deprecated_member_use

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

/// The content of a sheet that listens to its controller itself.
///
/// It redraws as the state read in [builder] changes. Closing clears that
/// state while the sheet is still leaving the screen, so once [open] is false
/// it keeps what it last drew.
class TdSheetContent extends StatefulWidget {
  const TdSheetContent({super.key, required this.open, required this.builder});

  /// Whether the sheet is open. It reads the observable that opens the sheet.
  final bool Function() open;

  final WidgetBuilder builder;

  @override
  State<TdSheetContent> createState() => _TdSheetContentState();
}

class _TdSheetContentState extends State<TdSheetContent> {
  Widget _last = const SizedBox.shrink();

  @override
  Widget build(BuildContext context) => Obx(() {
    if (widget.open()) _last = widget.builder(context);
    return _last;
  });
}
