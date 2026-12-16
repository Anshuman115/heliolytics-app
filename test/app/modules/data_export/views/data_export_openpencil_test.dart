// ignore_for_file: deprecated_member_use

import 'package:flutter/widgets.dart';

import 'package:heliolytics/app/modules/data_export/views/data_export_view.dart';

import '../../../core/support/screen_harness.dart';
import '../data_export_view_support.dart';

Widget _screen(DataExportViewFixture fixture) {
  fixture.put();
  return const DataExportView();
}

void main() {
  screenCaptureTests('you-settings/data-export', {
    '00-range-picker': () => _screen(DataExportViewFixture.rangePicker()),
    '01-exporting': () => _screen(DataExportViewFixture.exporting()),
    '02-ready-to-share': () => _screen(DataExportViewFixture.ready()),
    '03-failed': () => _screen(DataExportViewFixture.failed()),
    '04-custom-range-sheet': () => _screen(DataExportViewFixture.customRange()),
    '05-offline': () => _screen(DataExportViewFixture.offline()),
  });
}
