// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The root of every routed page.
///
/// It keeps the page clear of the status bar, the cutout and the keyboard,
/// and it scrolls when the content is taller than the screen. A short page
/// fills the screen, so a [Spacer] in the page still pushes its actions down.
class TdScreen extends StatelessWidget {
  const TdScreen({
    super.key,
    required this.child,
    this.padding = screenPadding,
    this.bottom,
  });

  /// The space a page keeps from the screen edges.
  static const EdgeInsets screenPadding = EdgeInsets.fromLTRB(
    TdSize.sp16,
    TdSize.sp18,
    TdSize.sp16,
    TdSize.sp16,
  );

  /// The page content, laid out at least as tall as the screen.
  final Widget child;

  /// The space between [child] and the screen edges.
  final EdgeInsets padding;

  /// Actions that stay above the keyboard, where Pen pins them.
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Scaffold(
      backgroundColor: colors.bg,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(padding: padding, child: child),
            ),
          ],
        ),
      ),
      bottomNavigationBar: bottom == null
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.only(
                  left: padding.left,
                  right: padding.right,
                  bottom: padding.bottom,
                ),
                child: bottom,
              ),
            ),
    );
  }
}
