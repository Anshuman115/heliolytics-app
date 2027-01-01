import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/app_release.dart';
import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/data/services/app/usage_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/modules/about/controllers/about_controller.dart';

import '../../support/usage_support.dart';
import '../updates/updates_test_support.dart';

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
    AppRelease? newest,
    String siteId = 'site',
  }) : versionService = version ?? installedVersion(),
       platformWord = platform,
       releases = FakeReleases(release: newest),
       usage = testUsage(siteId: siteId) {
    when(() => auth.readName()).thenAnswer((_) async => name);
    when(() => auth.readMac()).thenAnswer((_) async => mac);
  }

  final MockAuth auth = MockAuth();
  final AppVersionService versionService;
  final String platformWord;
  final FakeReleases releases;
  final UsageService usage;

  AboutController build() => AboutController(
    version: versionService,
    releases: releases,
    auth: auth,
    usage: usage,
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
