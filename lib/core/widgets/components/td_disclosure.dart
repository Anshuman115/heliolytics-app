import 'package:flutter/widgets.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

/// A toggle with its chevron next to the label or at the end of a row.
class TdDisclosure extends StatelessWidget {
  const TdDisclosure({
    super.key,
    required this.label,
    required this.expanded,
    required this.onTap,
    this.inline = false,
  });

  final Widget label;
  final bool expanded;
  final VoidCallback onTap;
  final bool inline;

  @override
  Widget build(BuildContext context) => Semantics(
    expanded: expanded,
    child: TdTap(
      onTap: onTap,
      child: Row(
        mainAxisSize: inline ? MainAxisSize.min : MainAxisSize.max,
        spacing: TdSize.sp4,
        children: [
          if (inline) Flexible(child: label) else Expanded(child: label),
          Icon(
            expanded ? TdIcons.chevronUp : TdIcons.chevronDown,
            size: inline ? TdSize.sp14 : TdSize.sp18,
            color: context.td.mut,
          ),
        ],
      ),
    ),
  );
}
