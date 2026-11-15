import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/core/constants.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/strap/link/band_session_provider.dart';
import 'package:heliolytics/strap/link/band_session_state.dart';
import 'package:heliolytics/strap/vibration/find_device_service.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern_service.dart';

/// Which strap endpoint a diagnostics vibration test exercises.
enum VibrationTest {
  /// Find-device buzz, endpoint 0x001a.
  findDevice,

  /// Try-vibration flag on the pattern endpoint, 0x0018.
  pattern,
}

enum VibrationTestPhase { idle, connecting, buzzing, done, error }

class VibrationTestState {
  final VibrationTestPhase phase;
  final String? errorMessage;

  const VibrationTestState({
    this.phase = VibrationTestPhase.idle,
    this.errorMessage,
  });

  bool get isBusy =>
      phase == VibrationTestPhase.connecting ||
      phase == VibrationTestPhase.buzzing;
}

class VibrationTestNotifier
    extends FamilyNotifier<VibrationTestState, VibrationTest> {
  @override
  VibrationTestState build(VibrationTest arg) => const VibrationTestState();

  void _log(String msg) =>
      AppLogger.instance.log(msg, tag: 'vibration_test_${arg.name}');

  Future<void> run() async {
    if (state.isBusy) return;
    state = const VibrationTestState(phase: VibrationTestPhase.connecting);
    final wasConnected = ref.read(bandSessionProvider).isConnected;
    try {
      await ref.read(bandSessionProvider.notifier).withLink(
        BandSessionOp.motorProof,
        (link) async {
          void buzzing() => state = const VibrationTestState(
            phase: VibrationTestPhase.buzzing,
          );
          switch (arg) {
            case VibrationTest.findDevice:
              await FindDeviceService(log: _log).buzz(
                link,
                onBuzzing: buzzing,
                requestCapabilities: !wasConnected,
              );
            case VibrationTest.pattern:
              buzzing();
              await VibrationPatternService(log: _log).testBuzz(
                link,
                type: vibrationTypeAppAlerts,
                pattern: VibrationPattern.appAlertsDefault,
              );
          }
        },
      );
    } catch (e) {
      _log('ERROR: $e');
      state = VibrationTestState(
        phase: VibrationTestPhase.error,
        errorMessage: e.toString(),
      );
    }
  }
}

final vibrationTestProvider =
    NotifierProvider.family<
      VibrationTestNotifier,
      VibrationTestState,
      VibrationTest
    >(VibrationTestNotifier.new);
