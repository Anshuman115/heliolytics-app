import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/modules/strap/controllers/live_hr_provider.dart';

mixin LiveHrScreenLifecycle<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  static int _activeScreens = 0;

  @override
  void initState() {
    super.initState();
    _activeScreens++;
  }

  @override
  void activate() {
    super.activate();
    _activeScreens++;
  }

  @override
  void deactivate() {
    _activeScreens--;
    if (_activeScreens == 0) {
      final live = ref.read(liveHrProvider);
      if (live.isLive || live.isConnecting) {
        ref.read(liveHrProvider.notifier).stopMonitoring();
      }
    }
    super.deactivate();
  }
}
