import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/models/strap_battery_status.dart';
import 'package:heliolytics/app/data/services/strap/modules/strap_auth_info_module.dart';
import 'package:heliolytics/app/data/services/strap/modules/strap_battery_module.dart';
import 'package:heliolytics/app/data/services/strap/modules/strap_connection_size_module.dart';
import 'package:heliolytics/app/data/services/strap/modules/strap_live_activity_module.dart';

Uint8List _hex(String text) => Uint8List.fromList([
  for (final byte in text.trim().split(' ')) int.parse(byte, radix: 16),
]);

void main() {
  group('battery module (0x0029)', () {
    test('decodes captured June version reply `02 01`', () {
      final version = parseStrapBatteryVersion(_hex('02 01'));

      expect(version, isNotNull);
      expect(version!.version, 1);
      expect(version.trickleCharge, isNull);
      expect(version.solarCharge, isNull);
    });

    test('decodes version reply with optional trickle and solar flags', () {
      final version = parseStrapBatteryVersion(_hex('02 03 01 00'));

      expect(version, isNotNull);
      expect(version!.version, 3);
      expect(version.trickleCharge, isTrue);
      expect(version.solarCharge, isFalse);
    });

    test('decodes captured June 21-byte reply', () {
      final status = parseStrapBatteryStatus(
        _hex('04 0f 28 00 b2 07 01 01 05 1e 00 16 ea 07 06 15 0b 10 27 16 3e'),
      );

      expect(status, isNotNull);
      expect(status!.flags, 0x0f);
      expect(status.level, 40);
      expect(status.chargeState, StrapChargeState.notCharging);
      expect(status.isCharging, isFalse);
      expect(status.lastFullChargeAt, isNull);
      expect(status.lastChargeAt, DateTime.utc(2026, 6, 21, 5, 46, 39));
      expect(status.lastChargeLevel, 62);
      expect(status.batteryLifeMinutes, isNull);
      expect(status.chargeTimeMinutes, isNull);
    });

    test('decodes captured `04 0f 27` and `04 0f 26` level updates', () {
      final s39 = parseStrapBatteryStatus(
        _hex('04 0f 27 00 b2 07 01 01 05 1e 00 16 ea 07 06 15 0b 10 27 16 3e'),
      );
      final s38 = parseStrapBatteryStatus(
        _hex('04 0f 26 00 b2 07 01 01 05 1e 00 16 ea 07 06 15 0b 10 27 16 3e'),
      );

      expect(s39?.level, 39);
      expect(s38?.level, 38);
    });

    test('decodes reply with flags `01` leaving optional fields null', () {
      final status = parseStrapBatteryStatus(_hex('04 01 55 01'));

      expect(status, isNotNull);
      expect(status!.level, 85);
      expect(status.chargeState, StrapChargeState.charging);
      expect(status.isCharging, isTrue);
      expect(status.lastFullChargeAt, isNull);
      expect(status.lastChargeAt, isNull);
      expect(status.lastChargeLevel, isNull);
      expect(status.batteryLifeMinutes, isNull);
      expect(status.chargeTimeMinutes, isNull);
    });

    test('decodes push `05` with charging and full states plus life/time', () {
      final push = parseStrapBatteryStatus(
        _hex('05 31 64 02 80 38 01 00 5a 00'),
      );

      expect(push, isNotNull);
      expect(push!.level, 100);
      expect(push.chargeState, StrapChargeState.full);
      expect(push.isCharging, isTrue);
      expect(push.batteryLifeMinutes, 80000);
      expect(push.chargeTimeMinutes, 90);
    });

    test('returns null for truncated or unknown replies', () {
      expect(parseStrapBatteryStatus(_hex('04 0f 28')), isNull);
      expect(parseStrapBatteryStatus(_hex('01 00')), isNull);
    });
  });

  group('connection size module (0x0015)', () {
    test('decodes captured June `02 f4 00` as 244 and `02 14 00` as 20', () {
      expect(parseConnectionPayloadSize(_hex('02 f4 00')), 244);
      expect(parseConnectionPayloadSize(_hex('02 14 00')), 20);
    });

    test('rejects n + 3 outside 23..247', () {
      expect(parseConnectionPayloadSize(_hex('02 13 00')), isNull);
      expect(parseConnectionPayloadSize(_hex('02 f5 00')), isNull);
      expect(parseConnectionPayloadSize(_hex('02 00 f7')), isNull);
    });

    test('detects ping `03`', () {
      expect(isConnectionSizePing(_hex('03')), isTrue);
      expect(isConnectionSizePing(_hex('02 f4 00')), isFalse);
    });
  });

  group('live activity module (0x0016)', () {
    test('decodes captured June query reply', () {
      final activity = parseStrapLiveActivity(
        _hex('04 01 0c 7c 0e 00 00 09 0a 00 00 e8 02 00 00'),
      );

      expect(activity, isNotNull);
      expect(activity!.flags, 0x0c);
      expect(activity.steps, 3708);
      expect(activity.distanceMeters, 2569);
      expect(activity.caloriesKcal, 744);
      expect(activity.running, isNull);
      expect(activity.walking, isNull);
      expect(activity.gaitRaw, isNull);
    });

    test('decodes captured push `07`', () {
      final push = parseStrapLiveActivity(
        _hex('07 0c ed 00 00 00 b1 00 00 00 0e 00 00 00'),
      );

      expect(push, isNotNull);
      expect(push!.steps, 237);
      expect(push.distanceMeters, 177);
      expect(push.caloriesKcal, 14);
    });

    test('decodes running, walking and keeps gait bytes raw', () {
      final activity = parseStrapLiveActivity(
        _hex('07 13 64 00 00 00 0a 00 00 00 14 00 00 00 de ad be ef'),
      );

      expect(activity, isNotNull);
      expect(activity!.steps, 100);
      expect(activity.running, 10);
      expect(activity.walking, 20);
      expect(activity.distanceMeters, isNull);
      expect(activity.caloriesKcal, isNull);
      expect(activity.gaitRaw, _hex('de ad be ef'));
    });

    test('rejects non-OK query status', () {
      expect(
        parseStrapLiveActivity(
          _hex('04 00 0c 7c 0e 00 00 09 0a 00 00 e8 02 00 00'),
        ),
        isNull,
      );
    });
  });

  group('authorization info module (0x0082)', () {
    test('decodes captured June `10 00 01 01 02 00 00 01 01 00 01`', () {
      final info = parseStrapAuthInfo(_hex('10 00 01 01 02 00 00 01 01 00 01'));

      expect(info, isNotNull);
      expect(info!.version, 1);
      expect(info.apiLevel, 2);
      expect(info.allowLocalBinding, 0);
      expect(info.supportsPrepareBind, isTrue);
      expect(info.boundAppIds, [0]);
      expect(info.supportsDeviceReady, isTrue);
      expect(info.newBindingProcedure, isNull);
      expect(info.unbindToSystemCleaningPage, isNull);
    });

    test('decodes multiple bound app ids and trailing optional booleans', () {
      final info = parseStrapAuthInfo(
        _hex('10 00 01 02 04 00 01 00 02 03 07 01 01 00'),
      );

      expect(info, isNotNull);
      expect(info!.version, 2);
      expect(info.apiLevel, 4);
      expect(info.allowLocalBinding, 1);
      expect(info.supportsPrepareBind, isFalse);
      expect(info.boundAppIds, [3, 7]);
      expect(info.supportsDeviceReady, isTrue);
      expect(info.newBindingProcedure, isTrue);
      expect(info.unbindToSystemCleaningPage, isFalse);
    });
  });
}
