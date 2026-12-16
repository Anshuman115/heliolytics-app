import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/services/app/app_version_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/modules/about/controllers/about_controller.dart';

class MockAuth extends Mock implements AuthKeyStorage {}

/// An [AppVersionService] preset with the OpenPencil values, without a platform
/// read.
AppVersionService installedVersion({
  String version = '1.0.2',
  String build = '3',
}) => AppVersionService()
  ..version.value = version
  ..buildNumber.value = build;

/// One About fixture: a mocked strap store and the controller under test.
class AboutFixture {
  AboutFixture({
    String? name = 'Helio Band',
    String? mac = 'AA:BB:CC:DD:EE:A3:F2',
    AppVersionService? version,
    String platform = 'Android',
  }) : versionService = version ?? installedVersion(),
       platformWord = platform {
    when(() => auth.readName()).thenAnswer((_) async => name);
    when(() => auth.readMac()).thenAnswer((_) async => mac);
  }

  final MockAuth auth = MockAuth();
  final AppVersionService versionService;
  final String platformWord;

  AboutController build() => AboutController(
    version: versionService,
    auth: auth,
    platform: platformWord,
  );

  /// The controller after its onInit load has settled.
  Future<AboutController> loaded() async {
    final controller = build();
    Get.put(controller);
    await controller.load();
    return controller;
  }
}
