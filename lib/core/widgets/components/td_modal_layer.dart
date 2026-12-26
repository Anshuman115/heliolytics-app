// ignore_for_file: deprecated_member_use

import 'dart:math';

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/td_motion.dart';

const Duration _duration = Duration(milliseconds: 180);

/// The sheets and dialogs a page draws over itself: the scrim, the motion, and
/// the taps, focus and screen reader kept off the page behind.
///
/// It stays mounted over the page in the host's Stack. A [child] opens the
/// modal and a null one closes it; the last child stays drawn, taking no
/// input, until it has left. A child of another type or key takes the open
/// modal's place at once. The child draws its own card, pads it for the bottom
/// inset and scrolls inside the height left to it.
///
/// Back is the host's: a `TdSheetScope` that follows the page's state.
class TdModalLayer extends StatefulWidget {
  const TdModalLayer({
    super.key,
    required this.child,
    required this.label,
    required this.onDismiss,
    this.alignment = Alignment.bottomCenter,
    this.scrim,
  });

  final Widget? child;

  /// What a screen reader calls the modal.
  final String label;

  /// A tap on the scrim; null keeps the modal up.
  final VoidCallback? onDismiss;

  /// A modal at the bottom edge rises in; any other only fades.
  final Alignment alignment;

  /// The wash over the page; null is the ink one.
  final Color? scrim;

  @override
  State<TdModalLayer> createState() => _TdModalLayerState();
}

class _TdModalLayerState extends State<TdModalLayer>
    with SingleTickerProviderStateMixin {
  /// A modal that is open when the page is first built does not animate in.
  late final AnimationController _motion = AnimationController(
    vsync: this,
    value: _open ? 1 : 0,
  );
  final FocusScopeNode _focus = FocusScopeNode(debugLabel: 'TdModalLayer');

  /// The modal on screen: the open one, or the last one while it leaves.
  TdModalLayer? _shown;

  /// The open modal's theme, so one that leaves keeps the day tone it had.
  ThemeData? _theme;

  bool get _open => widget.child != null;

  @override
  void initState() {
    super.initState();
    _motion.addStatusListener((status) {
      if (status.isDismissed && !_open) setState(() => _shown = null);
    });
    if (!_open) return;
    _shown = widget;
    _takeFocus();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.duration = tdMotion(context, _duration);
    if (_motion.isAnimating && _motion.duration == Duration.zero) {
      _motion.value = _open ? 1 : 0;
    }
  }

  @override
  void didUpdateWidget(TdModalLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_open) _shown = widget;
    if (_open == (oldWidget.child != null)) return;
    // Closing hands the focus back to what held it on the page.
    _focus.canRequestFocus = _open;
    if (_open) {
      _takeFocus();
      _motion.animateTo(1, curve: Curves.easeOut);
    } else {
      _motion.animateBack(0, curve: Curves.easeOut);
      if (_motion.isDismissed) _shown = null;
    }
  }

  /// Moves the focus in. While another route holds it, this waits for the
  /// page to get it back.
  void _takeFocus() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _open) _focus.enclosingScope?.setFirstFocus(_focus);
  });

  @override
  void dispose() {
    _motion.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    if (shown == null) return const SizedBox.shrink();
    if (_open) _theme = Theme.of(context);
    return BlockSemantics(
      child: AbsorbPointer(
        absorbing: !_open,
        child: FocusScope.withExternalFocusNode(
          focusScopeNode: _focus,
          includeSemantics: false,
          child: Theme(
            data: _theme!,
            child: _ModalFrame(
              motion: _motion,
              label: shown.label,
              onDismiss: shown.onDismiss,
              alignment: shown.alignment,
              scrim: shown.scrim,
              child: shown.child!,
            ),
          ),
        ),
      ),
    );
  }
}

/// The modal a see-through route is made of. It looks and moves like a
/// [TdModalLayer], on the route's own animation.
class TdRouteModal extends StatefulWidget {
  const TdRouteModal({
    super.key,
    required this.child,
    required this.label,
    required this.onDismiss,
    this.alignment = Alignment.bottomCenter,
    this.scrim,
  });

  final Widget child;

  /// What a screen reader calls the modal.
  final String label;

  /// A tap on the scrim; null keeps the modal up.
  final VoidCallback? onDismiss;

  /// A modal at the bottom edge rises in; any other only fades.
  final Alignment alignment;

  /// The wash over the page; null is the ink one.
  final Color? scrim;

  @override
  State<TdRouteModal> createState() => _TdRouteModalState();
}

class _TdRouteModalState extends State<TdRouteModal> {
  CurvedAnimation? _motion;
  Animation<double>? _route;
  bool? _still;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    final still = tdMotion(context, _duration) == Duration.zero;
    if (route == _route && still == _still) return;
    _route = route;
    _still = still;
    _motion?.dispose();
    // The route's length is its own, so with reduced motion the thresholds
    // show the modal on its first frame and drop it on the first one back.
    _motion = CurvedAnimation(
      parent: route,
      curve: still ? const Threshold(0) : Curves.easeOut,
      reverseCurve: still ? const Threshold(1) : Curves.easeOut.flipped,
    );
  }

  @override
  void dispose() {
    _motion?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ModalFrame(
    motion: _motion!,
    label: widget.label,
    onDismiss: widget.onDismiss,
    alignment: widget.alignment,
    scrim: widget.scrim,
    child: widget.child,
  );
}

/// The scrim and the modal over it, clear of the status bar and the keyboard.
class _ModalFrame extends StatelessWidget {
  const _ModalFrame({
    required this.motion,
    required this.label,
    required this.onDismiss,
    required this.alignment,
    required this.scrim,
    required this.child,
  });

  /// How far below its place a bottom modal starts.
  static const double _rise = 16;

  final Animation<double> motion;
  final String label;
  final VoidCallback? onDismiss;
  final Alignment alignment;
  final Color? scrim;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final top = media.padding.top;
    final keyboard = media.viewInsets.bottom;
    final sheet = alignment.y == 1;
    return FadeTransition(
      opacity: motion,
      alwaysIncludeSemantics: true,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTap: onDismiss,
            child: ColoredBox(
              color: scrim ?? context.td.ink.withValues(alpha: 0.45),
            ),
          ),
          Padding(
            // The same space above and below keeps a dialog in the middle.
            padding: EdgeInsets.only(
              top: top,
              bottom: sheet ? keyboard : max(top, keyboard),
            ),
            child: MediaQuery(
              data: media
                  .removePadding(removeTop: true)
                  .removeViewInsets(removeBottom: true),
              child: Align(
                alignment: alignment,
                child: AnimatedBuilder(
                  animation: motion,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(0, sheet ? _rise * (1 - motion.value) : 0),
                    child: child,
                  ),
                  child: Semantics(
                    // A modal that takes another's place is announced anew.
                    key: ValueKey((child.runtimeType, child.key)),
                    scopesRoute: true,
                    namesRoute: true,
                    explicitChildNodes: true,
                    label: label,
                    child: Material(
                      type: MaterialType.transparency,
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
