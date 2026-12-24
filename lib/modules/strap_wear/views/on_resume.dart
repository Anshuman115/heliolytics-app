import 'package:flutter/widgets.dart';

/// Calls [onResume] each time the app returns to the foreground, so a page
/// reads a permission changed in Android settings again.
class OnResume extends StatefulWidget {
  const OnResume({super.key, required this.onResume, required this.child});

  final VoidCallback onResume;
  final Widget child;

  @override
  State<OnResume> createState() => _OnResumeState();
}

class _OnResumeState extends State<OnResume> {
  late final AppLifecycleListener _listener = AppLifecycleListener(
    onResume: () => widget.onResume(),
  );

  @override
  void initState() {
    super.initState();
    _listener;
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
