import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/build_config.dart';
import 'package:heliolytics/data/services/api/api_service.dart';
import 'package:heliolytics/routes/release_hidden.dart';

import '../support/test_server.dart';

void main() {
  tearDown(() => debugSetRelease(false));

  test(
    'fixtures and the hidden controls follow the one debug build predicate',
    () {
      expect(releaseHiddenControls, !debugBuild);
      expect(ApiService(testServer()).fixturesAllowed, debugBuild);
    },
  );
}
