// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/sync_kinds/views/sync_kinds_view.dart';

import '../../../support/large_text.dart';
import '../sync_kinds_test_support.dart';

Widget _page(SyncKindsFixture fixture) {
  fixture.put();
  return const SyncKindsView();
}

final Map<String, Widget Function()> syncKindsPages = {
  'pulling': () => _page(
    SyncKindsFixture(
      kindsState: kindsWith(done: firstKinds(6), pulling: SyncKind.hrRecovery),
      runState: const SyncRunSnapshot(
        phase: SyncPhase.fetching,
        kind: SyncKind.hrRecovery,
        pages: 128,
        bytes: 11534336,
      ),
    ),
  ),
  'failed': () => _page(
    SyncKindsFixture(
      kindsState: kindsWith(
        done: allKindsBut({SyncKind.hrRecovery, SyncKind.sleep}),
        failed: [SyncKind.hrRecovery, SyncKind.sleep],
      ),
    ),
  ),
};

void main() => largeTextTests(syncKindsPages);
