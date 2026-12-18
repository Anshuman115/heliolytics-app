import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/utils/hr_zones.dart';
import 'package:heliolytics/app/data/models/hr_zones.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/hr_zones/controllers/hr_zones_controller.dart';
import 'package:heliolytics/app/modules/hr_zones/views/hr_zones_view.dart';

import '../../../support/hr_zones_support.dart';

/// 186 bpm from the owner's age, the profile the OpenPencil frames draw.
const HrZoneProfile openPencilHrZones = HrZoneProfile(
  maxHr: 186,
  source: MaxHrSource.age,
  fromServer: true,
  revision: 42,
);

/// 186 bpm with the third start moved from 70 to 75 percent (Z3 at 140 bpm).
const HrZoneProfile openPencilCustomHrZones = HrZoneProfile(
  maxHr: 186,
  source: MaxHrSource.age,
  zoneStartsPct: [50, 60, 75, 80, 90],
  fromServer: true,
  revision: 42,
);

bool _fallbacksRegistered = false;

void _registerFallbacks() {
  if (_fallbacksRegistered) return;
  _fallbacksRegistered = true;
  registerFallbackValue(<double>[]);
  registerFallbackValue(0);
}

/// One Heart zones screen over a mocked provider, for controllers, views and
/// captures.
class HrZonesScreen {
  HrZonesScreen({
    HrZoneProfile? profile,
    bool pending = false,
    bool fails = false,
    this.saveError,
  }) : profileState = profile ?? openPencilHrZones {
    _registerFallbacks();
    if (pending) {
      resolveCompleter = Completer<HrZoneProfile>();
      when(() => service.resolve()).thenAnswer((_) => resolveCompleter!.future);
    } else if (fails) {
      when(() => service.resolve()).thenThrow(
        const ApiException(
          type: ApiFailureType.clientError,
          path: '/api/hr-zones',
          statusCode: 503,
        ),
      );
    } else {
      when(() => service.resolve()).thenAnswer((_) async => profileState);
    }
    when(
      () => service.save(
        maxHrBpm: any(named: 'maxHrBpm'),
        zoneStartsPct: any(named: 'zoneStartsPct'),
      ),
    ).thenAnswer((invocation) async {
      final maxHrBpm = invocation.namedArguments[#maxHrBpm] as int?;
      final zoneStartsPct =
          invocation.namedArguments[#zoneStartsPct] as List<double>?;
      saves.add((maxHrBpm: maxHrBpm, zoneStartsPct: zoneStartsPct));
      final gate = saveGate;
      if (gate != null) await gate.future;
      final error = saveError;
      if (error != null) throw error;
      final current = profileState;
      final cleared = maxHrBpm == null && current.source == MaxHrSource.manual;
      final next = HrZoneProfile(
        maxHr: maxHrBpm ?? (cleared ? 187 : current.maxHr),
        source: maxHrBpm != null
            ? MaxHrSource.manual
            : (cleared ? MaxHrSource.age : current.source),
        zoneStartsPct: zoneStartsPct ?? defaultZoneStartsPct,
        revision: current.revision,
        fromServer: maxHrBpm != null || current.fromServer,
      );
      profileState = next;
      return next;
    });
    controller = HrZonesController(hrZones: service);
  }

  final MockHrZonesService service = MockHrZonesService();
  HrZoneProfile profileState;
  final ApiException? saveError;
  Completer<HrZoneProfile>? resolveCompleter;
  Completer<void>? saveGate;
  final List<({int? maxHrBpm, List<double>? zoneStartsPct})> saves = [];
  late final HrZonesController controller;

  /// Registers the controller for a view or capture.
  HrZonesController put() {
    Get.put(controller);
    return controller;
  }

  Widget view() => const HrZonesView();
}
