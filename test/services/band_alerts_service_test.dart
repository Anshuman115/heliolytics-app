import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/band_alerts/band_alerts_app_patterns_storage.dart';
import 'package:heliolytics/band_alerts/band_alerts_call_pattern_storage.dart';
import 'package:heliolytics/services/band_alerts_service.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern.dart';

import '../core/strap_health_config_provider_test.dart' show MemoryStore;

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  final saved = VibrationPattern.tryFrom(const [100, 200, 300, 400])!;

  group('BandAlertsAppPatterns', () {
    test('loads on first use, not on construction', () async {
      final store = MemoryStore();
      await BandAlertsAppPatternsStorage(store).save({'com.whatsapp': saved});

      final patterns = BandAlertsAppPatterns(
        BandAlertsAppPatternsStorage(store),
      );
      await settle();
      expect(patterns.patterns.value, isEmpty);

      expect(
        patterns.patternFor('com.whatsapp'),
        VibrationSlot.appAlerts.defaultPattern,
      );
      await settle();
      expect(patterns.patternFor('com.whatsapp'), saved);
      expect(
        patterns.patternFor('com.other'),
        VibrationSlot.appAlerts.defaultPattern,
      );
    });

    test('setPattern persists and the map is unmodifiable', () async {
      final store = MemoryStore();
      final patterns = BandAlertsAppPatterns(
        BandAlertsAppPatternsStorage(store),
      );
      patterns.start();
      await settle();
      await patterns.setPattern('com.whatsapp', saved);

      final fresh = BandAlertsAppPatterns(BandAlertsAppPatternsStorage(store))
        ..start();
      await settle();
      expect(fresh.patternFor('com.whatsapp'), saved);
      expect(() => fresh.patterns.value['x'] = saved, throwsUnsupportedError);
    });
  });

  group('BandAlertsCallPattern', () {
    test('loads on first use, not on construction', () async {
      final store = MemoryStore();
      await BandAlertsCallPatternStorage(store).save(saved);

      final call = BandAlertsCallPattern(BandAlertsCallPatternStorage(store));
      await settle();
      expect(call.pattern.value, VibrationSlot.incomingCall.defaultPattern);

      expect(call.current, VibrationSlot.incomingCall.defaultPattern);
      await settle();
      expect(call.current, saved);
    });

    test('setPattern persists and updates the value', () async {
      final store = MemoryStore();
      final call = BandAlertsCallPattern(BandAlertsCallPatternStorage(store));
      call.start();
      await settle();
      await call.setPattern(saved);
      expect(call.pattern.value, saved);

      final fresh = BandAlertsCallPattern(BandAlertsCallPatternStorage(store))
        ..start();
      await settle();
      expect(fresh.current, saved);
    });
  });
}
