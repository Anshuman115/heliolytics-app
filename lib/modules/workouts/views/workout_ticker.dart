import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

/// Bumps [tick] every [interval] while the page is on screen, so its clocks
/// move without a sensor update.
class WorkoutTicker extends StatefulWidget {
  const WorkoutTicker({
    super.key,
    required this.tick,
    required this.interval,
    required this.child,
  });

  final RxInt tick;
  final Duration interval;
  final Widget child;

  @override
  State<WorkoutTicker> createState() => _WorkoutTickerState();
}

class _WorkoutTickerState extends State<WorkoutTicker> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.interval, (_) => widget.tick.value++);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
