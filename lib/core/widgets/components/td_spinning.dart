import 'dart:async';

import 'package:flutter/widgets.dart';

/// Turns [child] continuously while the framework animations are enabled;
/// with animations off it holds still at the start, the frame Open design
/// draws for a loader.
class TdSpinning extends StatefulWidget {
  const TdSpinning({super.key, required this.child});

  final Widget child;

  @override
  State<TdSpinning> createState() => _TdSpinningState();
}

class _TdSpinningState extends State<TdSpinning>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(TdSpinning oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (!MediaQuery.disableAnimationsOf(context)) {
      if (!_controller.isAnimating) unawaited(_controller.repeat());
    } else if (_controller.isAnimating || _controller.value != 0) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(turns: _controller, child: widget.child);
  }
}
