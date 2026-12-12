import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:heliolytics/app/data/services/app/app_version_service.dart';

PackageInfo _info({String version = '1.0.2', String build = '3'}) =>
    PackageInfo(
      appName: 'Heliolytics',
      packageName: 'com.heliolytics.app',
      version: version,
      buildNumber: build,
    );

void main() {
  test('reads the installed version and build number', () async {
    final service = await AppVersionService(
      readPackageInfo: () async => _info(),
    ).init();

    expect(service.version.value, '1.0.2');
    expect(service.buildNumber.value, '3');
  });

  test('a failed read leaves the version empty', () async {
    final service = await AppVersionService(
      readPackageInfo: () async => throw StateError('no platform'),
    ).init();

    expect(service.version.value, '');
    expect(service.buildNumber.value, '');
  });
}
