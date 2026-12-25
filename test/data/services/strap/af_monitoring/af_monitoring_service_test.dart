import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/strap/af_monitoring/af_monitoring_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

import '../../../../support/memory_settings.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockBand extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class _Link extends BandLink {
  _Link(this.result) : super((_) {});

  final bool result;
  final sent = <bool>[];

  @override
  Future<bool> writeAfMonitoring(bool on) async {
    sent.add(on);
    return result;
  }
}

void main() {
  setUpAll(() => registerFallbackValue(BandSessionOp.strapConfig));

  late SettingsStore store;
  late _MockBand band;

  setUp(() {
    store = testSettings;
    band = _MockBand();
  });

  void linkAnswers(_Link link) {
    when(() => band.withLink<bool>(any(), any())).thenAnswer((call) {
      final body =
          call.positionalArguments[1] as Future<bool> Function(BandLink);
      return body(link);
    });
  }

  test('starts off and reads the stored value', () async {
    expect(AfMonitoringService(store, band).enabled.value, false);

    await store.set(AfMonitoringService.storageKey, true);

    expect(AfMonitoringService(store, band).enabled.value, true);
  });

  test('a write the strap accepted is stored and shown', () async {
    final link = _Link(true);
    linkAnswers(link);
    final service = AfMonitoringService(store, band);

    await service.setEnabled(true);

    expect(link.sent, [true]);
    verify(() => band.endOwnerHold()).called(1);
    expect(service.enabled.value, isTrue);
    expect(store.getBool(AfMonitoringService.storageKey), isTrue);
    verify(
      () => band.withLink<bool>(BandSessionOp.strapConfig, any()),
    ).called(1);
  });

  test('a write the strap refused keeps the stored value', () async {
    await store.set(AfMonitoringService.storageKey, true);
    linkAnswers(_Link(false));
    final service = AfMonitoringService(store, band);

    await expectLater(
      service.setEnabled(false),
      throwsA(isA<AfMonitoringFailure>()),
    );

    expect(service.enabled.value, isTrue);
    expect(store.getBool(AfMonitoringService.storageKey), isTrue);
  });

  test('an unavailable strap is a failure and stores nothing', () async {
    when(
      () => band.withLink<bool>(any(), any()),
    ).thenThrow(const BandUnavailable('Strap busy'));
    final service = AfMonitoringService(store, band);

    await expectLater(
      service.setEnabled(true),
      throwsA(
        isA<AfMonitoringFailure>().having(
          (e) => e.message,
          'message',
          'Strap busy',
        ),
      ),
    );

    expect(service.enabled.value, isFalse);
    expect(store.getBool(AfMonitoringService.storageKey), isNull);
  });
}
