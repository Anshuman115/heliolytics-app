import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/data/services/app/usage_service.dart';

import 'memory_settings.dart';

/// A [UsageService] over the test's settings. Without a [siteId] it sends
/// nothing, like a build made from the source.
UsageService testUsage({
  String siteId = '',
  String url = 'http://127.0.0.1:1',
  DateTime Function()? now,
}) => UsageService(
  settings: testSettings,
  version: AppVersionService()..version.value = '1.3.2',
  androidVersion: () async => '15',
  siteId: siteId,
  url: url,
  now: now,
);
