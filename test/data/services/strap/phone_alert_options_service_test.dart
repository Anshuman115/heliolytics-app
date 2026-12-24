import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/phone_alert_options.dart';
import 'package:heliolytics/data/models/vibration_pattern.dart';
import 'package:heliolytics/data/services/strap/phone_alert_options_service.dart';

import '../../../support/memory_settings.dart';

void main() {
  test('never saved: alerts behave as before the page existed', () {
    final options = PhoneAlertOptionsService(testSettings).current;

    expect(options.quietHours?.enabled, isFalse);
    expect(options.quietHours?.from, '22:00');
    expect(options.quietHours?.to, '07:00');
    expect(options.callsToo, isFalse);
    expect(options.callBuzz?.length, 'untilAnswered');
    expect(options.callBuzz?.pulsed, isTrue);
    expect(options.appBuzz?.pattern, VibrationSlot.appAlerts.defaultPattern);
  });

  test('each preset is a pattern the per-app editor can save', () {
    final appBuzz = PhoneAlertOptionsService.defaults.appBuzz!;

    for (final preset in AppBuzzPreset.values) {
      final steps = appBuzz.patternFor(preset)!.onOffMs;
      expect(VibrationPattern.tryFrom(steps), isNotNull, reason: preset.name);
    }
    expect(appBuzz.patternFor(AppBuzzPreset.double)?.onOffMs, [
      300,
      600,
      300,
      600,
    ]);
  });

  test('a saved choice is laid over the defaults and read at once', () async {
    final service = PhoneAlertOptionsService(testSettings);

    await service.save(
      const PhoneAlertOptions(
        quietHours: QuietHours(from: '23:00'),
        callBuzz: CallBuzz(length: '15s'),
      ),
    );
    final options = await service.load();

    expect(options.quietHours?.from, '23:00');
    expect(options.quietHours?.to, '07:00');
    expect(options.quietHours?.enabled, isFalse);
    expect(options.callBuzz?.length, '15s');
    expect(options.callBuzz?.pulsed, isTrue);
    expect(options.appBuzz?.preset, 'single');
  });

  test('unreadable saved json falls back to the defaults', () async {
    final service = PhoneAlertOptionsService(
      await openMemorySettings({PhoneAlertOptionsService.savedKey: '{'}),
    );

    expect(service.current.quietHours?.from, '22:00');
  });
}
