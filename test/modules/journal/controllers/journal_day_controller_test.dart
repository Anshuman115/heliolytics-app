import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/data/models/journal.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../support/memory_settings.dart';
import '../journal_test_support.dart';

const _today = '2026-11-30';
const _older = '2026-11-28';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late JournalFixture journal;

  setUp(() async {
    await openMemorySettings();
    journal = JournalFixture();
  });
  tearDown(resetGetx);

  test('a reply for the day left behind is ignored', () async {
    final slow = journal.reads[_today] = Completer<Journal>();
    journal.store(_older, tags: ['ill']);
    final day = _today.obs;
    final row = Get.put(journal.row(day));

    day.value = _older;
    await pumpEventQueue();
    slow.complete(
      const Journal(
        days: [
          JournalDay(dayKey: _today, tags: ['travel']),
        ],
      ),
    );
    await pumpEventQueue();

    expect(row.note?.dayKey, _older);
    expect(row.note?.tags, ['ill']);
  });

  test('a save shows, and an older reply does not undo it', () async {
    final slow = journal.reads[_today] = Completer<Journal>();
    final row = Get.put(journal.row(_today.obs));

    journal.changes.add(const JournalDay(dayKey: _today, tags: ['alcohol']));
    await pumpEventQueue();
    slow.complete(const Journal());
    await pumpEventQueue();

    expect(row.note?.tags, ['alcohol']);
  });

  test('a server without a journal hides the row', () async {
    journal.readError = const ApiException(
      type: ApiFailureType.notFound,
      path: '/api/journal',
      statusCode: 404,
    );
    final row = Get.put(journal.row(_today.obs));
    await pumpEventQueue();

    expect(row.available.value, isFalse);
  });

  test('a failed read keeps the row and is read again', () async {
    journal
      ..readError = noAnswer
      ..store(_today, tags: ['ill']);
    final row = Get.put(journal.row(_today.obs));
    await pumpEventQueue();
    expect(row.available.value, isTrue);
    expect(row.note, isNull);

    journal.readError = null;
    row.retryLoad();
    await pumpEventQueue();
    expect(row.note?.tags, ['ill']);
  });
}
