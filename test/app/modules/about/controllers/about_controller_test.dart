import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/modules/about/controllers/about_controller.dart';

import '../about_test_support.dart';

void main() {
  tearDown(() {
    Get.reset();
  });

  test('loading while the strap read runs, then the about state', () async {
    final gate = Completer<String?>();
    final fixture = AboutFixture();
    when(() => fixture.auth.readName()).thenAnswer((_) => gate.future);
    final controller = fixture.build();
    Get.put(controller);

    final loading = controller.load();
    expect(controller.pageState, AboutPageState.loading);
    expect(controller.status.value, LoadStatus.loading);

    gate.complete('Helio Band');
    await loading;

    expect(controller.pageState, AboutPageState.about);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.strapName.value, 'Helio Band');
    expect(controller.strapTail, 'A3F2');
    expect(controller.strapLabel, 'Helio Band ..A3F2');
    expect(controller.version, '1.0.2');
    expect(controller.buildNumber, '3');
    expect(controller.platform, 'Android');
  });

  test('not-configured when no version is known', () async {
    final fixture = AboutFixture(version: installedVersion(version: ''));
    final controller = await fixture.loaded();

    expect(controller.pageState, AboutPageState.notConfigured);
  });

  test('a strap with no saved name draws no strap label', () async {
    final fixture = AboutFixture(name: null);
    final controller = await fixture.loaded();

    expect(controller.pageState, AboutPageState.about);
    expect(controller.strapLabel, '');
  });

  test('a strap with no saved MAC tail draws the bare name', () async {
    final fixture = AboutFixture(mac: null);
    final controller = await fixture.loaded();

    expect(controller.strapTail, isNull);
    expect(controller.strapLabel, 'Helio Band');
  });

  test(
    'a failed strap read keeps the about figures and clears the name',
    () async {
      final fixture = AboutFixture();
      when(() => fixture.auth.readName()).thenThrow(Exception('store gone'));
      final controller = fixture.build();
      Get.put(controller);

      await controller.load();

      expect(controller.status.value, LoadStatus.failed);
      expect(controller.pageState, AboutPageState.about);
      expect(controller.strapName.value, isNull);
      expect(controller.strapLabel, '');
      expect(controller.version, '1.0.2');
    },
  );

  test('a stale load never replaces a newer one', () async {
    final fixture = AboutFixture();
    final firstGate = Completer<String?>();
    var read = 0;
    when(() => fixture.auth.readName()).thenAnswer((_) {
      read++;
      return read == 1
          ? firstGate.future
          : Future<String?>.value('Second Band');
    });
    final controller = fixture.build();
    Get.put(controller);

    final first = controller.load();
    final second = controller.load();
    await second;
    expect(controller.strapName.value, 'Second Band');

    firstGate.complete('First Band');
    await first;

    expect(controller.strapName.value, 'Second Band');
    expect(controller.strapLabel, 'Second Band ..A3F2');
  });
}
