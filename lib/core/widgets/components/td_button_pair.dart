// ignore_for_file: deprecated_member_use

import 'package:flutter/widgets.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';

/// The two answers of a dialog side by side, or one above the other when the
/// text is too large for half its width.
class TdButtonPair extends StatelessWidget {
  const TdButtonPair({super.key, required this.first, required this.second});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => tdStackedText(context)
      ? Column(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp8,
          children: [first, second],
        )
      : Row(
          spacing: TdSize.sp8,
          children: [
            Expanded(child: first),
            Expanded(child: second),
          ],
        );
}
