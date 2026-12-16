// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/cloud_api/views/cloud_api_view.dart';

import '../../../core/support/screen_harness.dart';
import '../cloud_api_test_support.dart';

Widget _screen(CloudApiFixture fixture) {
  fixture.put();
  return const CloudApiView();
}

void main() {
  setUpAll(registerCloudApiFallbacks);
  screenCaptureTests('you-settings/cloud-api', {
    '00-loading': () => _screen(CloudApiFixture.loading()),
    '01-load-failed': () => _screen(CloudApiFixture.loadFailed()),
    '02-filled': () => _screen(CloudApiFixture.filled(key: cloudApiOpenPencilKey)),
    '03-key-invalid': () => _screen(CloudApiFixture.keyInvalid()),
    '04-url-invalid': () => _screen(CloudApiFixture.urlInvalid()),
    '05-testing': () => _screen(CloudApiFixture.testing(key: cloudApiOpenPencilKey)),
    '06-test-connected': () =>
        _screen(CloudApiFixture.connected(key: cloudApiOpenPencilKey)),
    '07-test-failed': () =>
        _screen(CloudApiFixture.testFailed(key: cloudApiOpenPencilKey)),
    '08-saving': () => _screen(CloudApiFixture.saving(key: cloudApiOpenPencilKey)),
    '09-saved': () => _screen(CloudApiFixture.saved(key: cloudApiOpenPencilKey)),
  });
}
