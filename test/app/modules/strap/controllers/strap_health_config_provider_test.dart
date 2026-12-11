import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/app/data/services/strap/strap_health_config_service.dart';
import 'package:heliolytics/app/modules/strap/controllers/strap_health_config_provider.dart';

import '../../../data/services/strap/health_config/health_config_service_test.dart'
    show FakeHealthPort, response;
import '../../../data/services/strap/strap_health_config_service_test.dart'
    show HealthBandLink, TestBandSession, harness;

void main() {
  test('the notifier delegates commands to the service', () async {
    final port = FakeHealthPort([
      response(allDay: false),
      response(allDay: false),
      Uint8List.fromList([6, 1]),
      response(allDay: true),
    ]);
    final (container, _, preferences) = await harness(
      TestBandSession(() => HealthBandLink(port)),
    );
    final service = container.read(strapHealthConfigServiceProvider);
    final notifier = container.read(strapHealthConfigProvider.notifier);

    await notifier.load();
    expect(container.read(strapHealthConfigProvider).phase, StrapHealthConfigPhase.ready);
    expect(service.state.value.phase, StrapHealthConfigPhase.ready);

    await notifier.setAllDay(true);
    expect(service.state.value.config!.spo2AllDay, isTrue);
    expect(container.read(strapHealthConfigProvider).config!.spo2AllDay, isTrue);
    expect((await preferences.load()).allDay, isTrue);
  });

  test('a service change reaches the notifier', () async {
    final port = FakeHealthPort([
      response(low: 0),
      response(low: 0),
      Uint8List.fromList([6, 1]),
      response(low: 85),
    ]);
    final (container, _, preferences) = await harness(
      TestBandSession(() => HealthBandLink(port)),
    );
    final service = container.read(strapHealthConfigServiceProvider);
    container.read(strapHealthConfigProvider.notifier);

    await service.load();
    await service.setLowAlert(85);

    expect(container.read(strapHealthConfigProvider).config!.spo2LowAlert, 85);
    expect(container.read(strapHealthConfigProvider).error, isNull);
    expect((await preferences.load()).lowAlert, 85);
  });
}
