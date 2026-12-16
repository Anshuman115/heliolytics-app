// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/models/strap_upload_queue.dart';
import 'package:heliolytics/app/modules/upload_queue/views/upload_queue_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../upload_queue_test_support.dart';

Widget _screen(UploadQueueFixture fixture, {int? sentNights}) {
  final controller = fixture.put();
  if (sentNights != null) controller.sentNights.value = sentNights;
  return const UploadQueueView();
}

void main() {
  screenCaptureTests('strap/upload-queue', {
    'empty': () => _screen(UploadQueueFixture()),
    'failed': () =>
        _screen(UploadQueueFixture(summary: waiting, run: failedRun)),
    'loading': () => _screen(
      UploadQueueFixture(summary: waiting)..restoreGate = Completer<void>(),
    ),
    'offline': () {
      final fixture = UploadQueueFixture(summary: waiting);
      fixture.connectivity.markSavedCopy(DateTime.utc(2026, 11, 30));
      return _screen(fixture);
    },
    'sent': () => _screen(UploadQueueFixture(), sentNights: 3),
    'three-waiting': () => _screen(UploadQueueFixture(summary: waiting)),
    'uploading': () =>
        _screen(UploadQueueFixture(summary: sending, run: uploadingRun)),
    'wi-fi-only': () => _screen(
      UploadQueueFixture(
        summary: waiting,
        queue: openPencilQueue(connection: UploadConnection.mobile),
      ),
    ),
  });
}
