import 'dart:async';

import 'package:flutter/widgets.dart';

/// Completes once an activity shows the app. An app Android started without a
/// screen builds no pages, and does nothing that needs one, before this.
Future<void> firstShown() {
  if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
    return Future<void>.value();
  }
  final shown = Completer<void>();
  late final AppLifecycleListener listener;
  listener = AppLifecycleListener(
    onResume: () {
      listener.dispose();
      shown.complete();
    },
  );
  return shown.future;
}
