import 'package:flutter/widgets.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';

/// Two items at the ends of one line; [end] moves under [start] when they do
/// not fit side by side.
class WorkoutEndsRow extends StatelessWidget {
  const WorkoutEndsRow({
    super.key,
    required this.start,
    this.end,
    this.minHeight = 0,
  });

  final Widget start;
  final Widget? end;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      alignment: Alignment.center,
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: TdSize.sp8,
          runSpacing: TdSize.sp4,
          children: [start, ?end],
        ),
      ),
    );
  }
}
