// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_button.dart';

/// Asks before Back throws away edits that are not saved.
///
/// The system back button and a [Navigator.maybePop] ask while [dirty] is
/// true, so the page's own back arrow must call [TdDiscardScope.leave].
class TdDiscardScope extends StatelessWidget {
  const TdDiscardScope({super.key, required this.dirty, required this.child});

  final bool dirty;
  final Widget child;

  static const String title = 'Discard changes?';
  static const String body = 'Your edits are not saved.';
  static const String keep = 'Keep editing';
  static const String discard = 'Discard';

  /// Goes back from [context], asking first when the page has edits.
  static Future<void> leave(BuildContext context) =>
      Navigator.of(context).maybePop();

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !dirty,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      final navigator = Navigator.of(context);
      final page = ModalRoute.of(context);
      final colors = context.td;
      final leave = await showDialog<bool>(
        context: context,
        barrierColor: colors.ink.withValues(alpha: 0.45),
        builder: (dialog) => _DiscardDialog(
          colors: colors,
          onKeep: () => Navigator.of(dialog).pop(false),
          onDiscard: () => Navigator.of(dialog).pop(true),
        ),
      );
      if (leave == true && page != null && page.isCurrent) navigator.pop();
    },
    child: child,
  );
}

class _DiscardDialog extends StatelessWidget {
  const _DiscardDialog({
    required this.colors,
    required this.onKeep,
    required this.onDiscard,
  });

  final TdColors colors;
  final VoidCallback onKeep;
  final VoidCallback onDiscard;

  /// The width and button height of the Bluetooth-off dialog.
  static const double _width = 300;
  static const double _buttonHeight = 44;

  @override
  Widget build(BuildContext context) => Center(
    child: Material(
      type: MaterialType.transparency,
      child: Container(
        width: _width,
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp20,
          TdSize.sp20,
          TdSize.sp20,
          TdSize.sp18,
        ),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(TdSize.r24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            Text(
              TdDiscardScope.title,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsValue,
                fontWeight: TdWeight.fwBold,
                letterSpacing: -0.4,
                color: colors.ink,
              ),
            ),
            Text(
              TdDiscardScope.body,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                color: colors.mut,
              ),
            ),
            Row(
              spacing: TdSize.sp8,
              children: [
                Expanded(
                  child: TdButton(
                    label: TdDiscardScope.discard,
                    kind: ButtonKind.secondary,
                    height: _buttonHeight,
                    radius: TdSize.rXl,
                    onPressed: onDiscard,
                  ),
                ),
                Expanded(
                  child: TdButton(
                    label: TdDiscardScope.keep,
                    height: _buttonHeight,
                    radius: TdSize.rXl,
                    onPressed: onKeep,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
