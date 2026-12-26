import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'package:heliolytics/core/theme/td_motion.dart';

/// The app's tap: it dims [child] while pressed, and with a [TdTapScope]
/// above it a small target also takes taps that just miss it.
///
/// A null [onTap] draws [child] alone, with no press and no button role,
/// unless [selected] says the child is a choice, or [control] says it is a
/// button that cannot act now.
/// Use a plain [GestureDetector] for a scrim: a whole-screen dim is no press.
class TdTap extends StatefulWidget {
  const TdTap({
    super.key,
    required this.onTap,
    required this.child,
    this.label,
    this.selected,
    this.control = false,
    this.behavior = HitTestBehavior.opaque,
  });

  /// The smallest side a target is drawn at where its page has the room.
  static const double minSize = 44;

  /// The smallest side a finger can hit, however small the target is drawn.
  static const double minReach = 48;

  final VoidCallback? onTap;

  /// What a screen reader says, for a target that draws no text.
  final String? label;

  /// Whether this choice is the chosen one; null for a target that is no choice.
  final bool? selected;

  /// Whether [child] is a button even with no [onTap]: a screen reader then
  /// calls it disabled instead of reading plain content.
  final bool control;

  final HitTestBehavior behavior;
  final Widget child;

  @override
  State<TdTap> createState() => _TdTapState();
}

class _TdTapState extends State<TdTap> with SingleTickerProviderStateMixin {
  static const double _pressedOpacity = 0.55;

  Duration _dimTime = Duration.zero;
  Duration _restTime = Duration.zero;

  AnimationController? _press;
  Animation<double> _opacity = kAlwaysCompleteAnimation;

  /// True while the finger is on a [TdTap] inside this one, which shows the
  /// press instead.
  bool _innerPressed = false;
  bool _held = false;

  AnimationController get _controller {
    final existing = _press;
    if (existing != null) return existing;
    final created =
        AnimationController(
          vsync: this,
          duration: _dimTime,
          reverseDuration: _restTime,
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && !_held) _press?.reverse();
        });
    setState(() {
      _opacity = created.drive(Tween(begin: 1, end: _pressedOpacity));
    });
    return _press = created;
  }

  void _down() {
    if (_innerPressed) return;
    _held = true;
    _controller.forward();
  }

  /// Lets go after the dim has shown, so a quick tap is seen too.
  void _release() {
    if (!_held) return;
    _held = false;
    final press = _controller;
    if (press.isCompleted) press.reverse();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dimTime = tdMotion(context, const Duration(milliseconds: 60));
    _restTime = tdMotion(context, const Duration(milliseconds: 180));
    _press
      ?..duration = _dimTime
      ..reverseDuration = _restTime;
  }

  @override
  void dispose() {
    _press?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final outer = context.getInheritedWidgetOfExactType<_InnerPress>()?.state;
    final faded = FadeTransition(
      opacity: _opacity,
      child: _InnerPress(state: this, child: widget.child),
    );
    return _TapArea(
      enabled: onTap != null,
      child: Semantics(
        // A choice or a disabled button has no tap to give it its own node.
        container: widget.selected != null || (widget.control && onTap == null),
        selected: widget.selected,
        button: onTap != null || widget.control || widget.selected != null
            ? true
            : null,
        enabled: widget.control ? onTap != null : null,
        label: widget.label,
        child: Listener(
          onPointerDown: onTap == null
              ? null
              : (_) => outer?._innerPressed = true,
          onPointerUp: (_) => outer?._innerPressed = false,
          onPointerCancel: (_) => outer?._innerPressed = false,
          child: GestureDetector(
            behavior: widget.behavior,
            onTapDown: onTap == null ? null : (_) => _down(),
            onTapUp: onTap == null ? null : (_) => _release(),
            onTapCancel: onTap == null ? null : _release,
            onTap: onTap,
            child: faded,
          ),
        ),
      ),
    );
  }
}

class _InnerPress extends InheritedWidget {
  const _InnerPress({required this.state, required super.child});

  final _TdTapState state;

  @override
  bool updateShouldNotify(_InnerPress oldWidget) => false;
}

/// Gives every small [TdTap] below it a finger-sized target without changing
/// the layout: a touch that lands on no target goes to the nearest visible one
/// whose centred [TdTap.minReach] square holds it. Sits once, at the app root.
class TdTapScope extends SingleChildRenderObjectWidget {
  const TdTapScope({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTapScope();
}

class _RenderTapScope extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      super.hitTest(result, position: _nearestTarget(position) ?? position);

  /// The centre of the small target a touch at [position] just missed.
  Offset? _nearestTarget(Offset position) {
    final near = <(double, Offset, _RenderTapArea)>[];
    for (final area in _RenderTapArea._attached) {
      if (!area.enabled || area.owner != owner || !area.hasSize) continue;
      if (area.size.isEmpty) continue;
      if (area.size.width >= TdTap.minReach &&
          area.size.height >= TdTap.minReach) {
        continue;
      }
      final box = MatrixUtils.transformRect(
        area.getTransformTo(this),
        Offset.zero & area.size,
      );
      final reach = Rect.fromCenter(
        center: box.center,
        width: box.width < TdTap.minReach ? TdTap.minReach : box.width,
        height: box.height < TdTap.minReach ? TdTap.minReach : box.height,
      );
      if (!reach.contains(position)) continue;
      final miss = Offset(
        position.dx - position.dx.clamp(box.left, box.right),
        position.dy - position.dy.clamp(box.top, box.bottom),
      ).distance;
      near.add((miss, box.center, area));
    }
    if (near.isEmpty) return null;
    final direct = _targetsAt(position);
    near.sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, center, area) in near) {
      if (direct.isNotEmpty) {
        // The touch is on a target already; only a smaller one inside it wins.
        if (direct.first == area) return null;
        if (!_isInside(area, direct.first)) continue;
      }
      // Covered, faded out or on a page behind: the centre does not reach it.
      if (_targetsAt(center).contains(area)) return center;
    }
    return null;
  }

  List<_RenderTapArea> _targetsAt(Offset position) {
    final result = BoxHitTestResult();
    super.hitTest(result, position: position);
    return [
      for (final entry in result.path)
        if (entry.target case final _RenderTapArea area when area.enabled) area,
    ];
  }

  static bool _isInside(RenderObject child, RenderObject ancestor) {
    for (RenderObject? at = child.parent; at != null; at = at.parent) {
      if (at == ancestor) return true;
    }
    return false;
  }
}

class _TapArea extends SingleChildRenderObjectWidget {
  const _TapArea({required this.enabled, required super.child});

  final bool enabled;

  @override
  _RenderTapArea createRenderObject(BuildContext context) =>
      _RenderTapArea(enabled);

  @override
  void updateRenderObject(BuildContext context, _RenderTapArea renderObject) {
    renderObject.enabled = enabled;
  }
}

class _RenderTapArea extends RenderProxyBox {
  _RenderTapArea(this.enabled);

  static final Set<_RenderTapArea> _attached = {};

  bool enabled;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _attached.add(this);
  }

  @override
  void detach() {
    _attached.remove(this);
    super.detach();
  }
}
