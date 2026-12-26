// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';

/// The toast densities: the 42 px master, the 35 px strap row and the 40 px
/// in-screen notice.
enum TdToastSize { regular, compact, card }

/// A dark pill above the nav with an optional icon and a label.
///
/// A screen reader says the label once, when the toast shows or its label
/// changes, so never put a ticking reading in it. An [action] stays its own
/// button, and a [TdTap] around the toast takes the label as its name.
class TdToast extends StatelessWidget {
  const TdToast({
    super.key,
    this.icon,
    required this.label,
    this.size = TdToastSize.regular,
    this.action,
  });

  final IconData? icon;
  final String label;
  final TdToastSize size;

  /// An action at the far end of the pill, e.g. the Undo of a delete; null
  /// keeps the label full width.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final compact = size == TdToastSize.compact;
    final card = size == TdToastSize.card;
    final fontSize = compact
        ? TdSize.fsSm
        : (card ? TdSize.fsLabel : TdSize.fsBody);
    final oneLine = action != null && !tdLargeText(context);
    final text = Semantics(
      liveRegion: true,
      // Without an action the label may merge into a tap around the toast.
      container: action != null,
      child: Text(
        label,
        maxLines: oneLine ? 1 : null,
        overflow: oneLine ? TextOverflow.ellipsis : null,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: fontSize,
          fontWeight: TdWeight.fwBold,
          color: colors.bg,
          height: compact
              ? 15 / fontSize
              : (card ? 17 / fontSize : 18 / fontSize),
        ),
      ),
    );
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: compact ? TdSize.sp10 : (card ? TdSize.sp11 : TdSize.sp12),
        horizontal: compact ? TdSize.sp15 : (card ? TdSize.sp16 : TdSize.sp18),
      ),
      decoration: BoxDecoration(
        color: colors.ink,
        borderRadius: BorderRadius.circular(card ? TdSize.rXl : TdSize.rPill),
      ),
      child: Row(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: compact ? 15 : (card ? 18 : 16),
              color: colors.acOnInk,
            ),
            const SizedBox(width: TdSize.sp8),
          ],
          if (action == null)
            Flexible(child: text)
          else ...[
            Expanded(child: text),
            action!,
          ],
        ],
      ),
    );
  }
}
