// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

import 'package:heliolytics/modules/upload_queue/controllers/upload_queue_controller.dart';
import 'package:heliolytics/modules/upload_queue/views/upload_queue_view.dart';

import '../../../support/large_text.dart';
import '../../../support/test_server.dart';
import '../upload_queue_test_support.dart';

Widget _page(
  UploadQueueFixture fixture, {
  void Function(UploadQueueController controller)? then,
}) {
  final controller = fixture.put();
  then?.call(controller);
  return const UploadQueueView();
}

final Map<String, Widget Function()> uploadQueuePages = {
  'loading': () => _page(
    UploadQueueFixture(summary: waiting)..restoreGate = Completer<void>(),
  ),
  'empty': () => _page(UploadQueueFixture()),
  'waiting': () => _page(UploadQueueFixture(summary: waiting)),
  'waiting-manual': () =>
      _page(UploadQueueFixture(summary: waiting, uploadAfterSync: false)),
  'waiting-refused': () => _page(
    UploadQueueFixture(summary: waiting),
    then: (controller) => controller.refusal.value =
        "Can't reach the server. Check your internet connection and that it "
        'runs.',
  ),
  'uploading': () =>
      _page(UploadQueueFixture(summary: sending, run: uploadingRun)),
  'failed': () => _page(UploadQueueFixture(summary: waiting, run: failedRun)),
  'signed-out': () {
    final fixture = UploadQueueFixture(summary: waiting);
    fixture.server.expire(testToken);
    return _page(fixture);
  },
  'offline': () {
    final fixture = UploadQueueFixture(summary: waiting);
    fixture.connectivity.markSavedCopy(DateTime.utc(2026, 11, 30));
    return _page(fixture);
  },
  'wifi-only': () => _page(
    UploadQueueFixture(
      summary: waiting,
      connection: ConnectivityResult.mobile,
    ),
  ),
  'waiting-and-blocked': () =>
      _page(UploadQueueFixture(summary: waitingAndBlocked)),
  'choice-not-saved': () => _page(
    UploadQueueFixture(),
    then: (controller) => controller.unsaved.value = UploadChoice.afterSync,
  ),
};

void main() => largeTextTests(uploadQueuePages);
