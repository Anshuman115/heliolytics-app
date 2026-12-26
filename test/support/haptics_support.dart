import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The types [AppHaptics] sends, as they reach the phone.
const String selectionTick = 'selectionClick';
const String lightTick = 'lightImpact';
const String actionTick = 'mediumImpact';
const String successTick = 'successNotification';
const String failureTick = 'errorNotification';

/// The plain vibration Android plays for a long press.
const String longPressTick = 'vibrate';

/// Puts the app on screen and collects, in order, every vibration it asks the
/// phone for until the test ends. With [fails] the phone refuses each one.
List<String> recordHaptics({bool fails = false}) {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final felt = <String>[];
  final messenger = binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method != 'HapticFeedback.vibrate') return null;
    felt.add((call.arguments as String?)?.split('.').last ?? longPressTick);
    if (fails) throw PlatformException(code: 'refused');
    return null;
  });
  binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  addTearDown(() {
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });
  return felt;
}

void moveAppTo(AppLifecycleState state) =>
    TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(state);
