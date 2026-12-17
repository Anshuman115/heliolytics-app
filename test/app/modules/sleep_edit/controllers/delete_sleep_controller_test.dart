import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/deleted_sleep.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/sleep_edit/controllers/delete_sleep_controller.dart';

import '../sleep_edit_test_support.dart';

void main() {
  setUpAll(registerSleepEditFallbacks);

  late MockSleepService sleep;
  late MockTrendsService trends;

  setUp(() {
    sleep = MockSleepService();
    trends = MockTrendsService();
  });

  DeleteSleepController night() => DeleteSleepController(
    sleep: sleep,
    trends: trends,
    dayKey: sleepEditDayKey,
    sleepId: sleepEditId,
    now: () => sleepEditNow,
  );

  DeleteSleepController list() => DeleteSleepController(
    sleep: sleep,
    trends: trends,
    now: () => sleepEditNow,
  );

  Future<DeleteSleepController> loadedNight({SleepDaySummary? summary}) async {
    when(
      () => trends.sleepDay(sleepEditDayKey),
    ).thenAnswer((_) async => summary ?? sleepEditSummary());
    final controller = night();
    await controller.load();
    return controller;
  }

  Future<DeleteSleepController> loadedList({DeletedSleepList? sessions}) async {
    when(
      () => sleep.fetchDeleted(),
    ).thenAnswer((_) async => sessions ?? deletedList());
    final controller = list();
    await controller.load();
    return controller;
  }

  test('the night route opens on the delete sheet', () async {
    when(
      () => trends.sleepDay(sleepEditDayKey),
    ).thenAnswer((_) async => sleepEditSummary());
    final controller = night();
    expect(controller.pageState, DeleteSleepState.loading);

    await controller.load();

    expect(controller.pageState, DeleteSleepState.confirm);
    expect(controller.title, 'Mon 30 Nov');
    expect(controller.score, 86);
    expect(controller.sleptMins, 466);
    expect(controller.efficiencyPct, 95);
    expect(controller.scoreDelta, 9);
    expect(controller.inBedMins, 491);
    expect(controller.wakeEvents, 2);
    expect(controller.naps, 0);
    expect(controller.startedAt, DateTime.utc(2026, 11, 30, 17, 28));
    expect(controller.endedAt, DateTime.utc(2026, 12, 1, 1, 14));
  });

  test('a failed night read is the error state', () async {
    when(() => trends.sleepDay(sleepEditDayKey)).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/stress',
      ),
    );
    final controller = night();

    await controller.load();

    expect(controller.pageState, DeleteSleepState.error);
    expect(controller.nightStatus.value, LoadStatus.failed);
  });

  test('a delete lands and offers undo', () async {
    final controller = await loadedNight();
    when(() => sleep.deleteSession(sleepEditId)).thenAnswer((_) async {});

    expect(await controller.delete(), isTrue);

    expect(controller.pageState, DeleteSleepState.deletedUndo);
    expect(controller.nightDeleted.value, isTrue);
    expect(controller.summary.value, isNull);
    expect(controller.deleting.value, isFalse);
    verify(() => sleep.deleteSession(sleepEditId)).called(1);
  });

  test('a failed delete keeps the night and can be retried', () async {
    final controller = await loadedNight();
    var calls = 0;
    when(() => sleep.deleteSession(sleepEditId)).thenAnswer((_) async {
      calls++;
      if (calls == 1) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/sleep/slp_01J',
        );
      }
    });

    expect(await controller.delete(), isFalse);

    expect(controller.pageState, DeleteSleepState.deleteFailed);
    expect(controller.deleteFailed.value, isTrue);
    expect(controller.summary.value, isNotNull);
    expect(controller.nightDeleted.value, isFalse);

    expect(await controller.delete(), isTrue);
    expect(controller.pageState, DeleteSleepState.deletedUndo);
    expect(controller.deleteFailed.value, isFalse);
  });

  test('a failed delete keeps the server message', () async {
    final controller = await loadedNight();
    when(() => sleep.deleteSession(sleepEditId)).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.conflict,
        path: '/api/sleep/slp_01J',
        statusCode: 409,
        message: 'Night already deleted',
      ),
    );

    expect(await controller.delete(), isFalse);

    expect(controller.deleteError.value?.message, 'Night already deleted');
  });

  test('undo restores the night and reads its card again', () async {
    final controller = await loadedNight();
    when(() => sleep.deleteSession(sleepEditId)).thenAnswer((_) async {});
    when(() => sleep.restoreSession(sleepEditId)).thenAnswer((_) async {});
    await controller.delete();

    expect(await controller.undo(), isTrue);

    expect(controller.nightDeleted.value, isFalse);
    expect(controller.pageState, DeleteSleepState.confirm);
    expect(controller.score, 86);
    verify(() => sleep.restoreSession(sleepEditId)).called(1);
    verify(() => trends.sleepDay(sleepEditDayKey)).called(2);
  });

  test('a failed undo keeps the night deleted', () async {
    final controller = await loadedNight();
    when(() => sleep.deleteSession(sleepEditId)).thenAnswer((_) async {});
    when(() => sleep.restoreSession(sleepEditId)).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.conflict,
        path: '/api/sleep/slp_01J/restore',
        statusCode: 409,
        code: 'hold_expired',
        message: 'The hold has ended',
      ),
    );
    await controller.delete();

    expect(await controller.undo(), isFalse);

    expect(controller.restoreFailed.value, isTrue);
    expect(controller.restoreError.value?.message, 'The hold has ended');
    expect(controller.nightDeleted.value, isTrue);
    expect(controller.pageState, DeleteSleepState.deletedUndo);
  });

  test('the list route shows the deleted sessions with days left', () async {
    final controller = await loadedList();

    expect(controller.pageState, DeleteSleepState.list);
    expect(controller.count, 2);
    expect(controller.items.length, 2);
    expect(controller.isEmpty, isFalse);
    expect(controller.daysLeft(controller.items.first), 6);
    expect(controller.restoreDots(controller.items.first), [
      true,
      true,
      true,
      true,
      true,
      true,
      false,
    ]);
    expect(controller.items.last.nap, isTrue);
    expect(controller.daysLeft(controller.items.last), 3);
    expect(
      controller.restoreDots(controller.items.last).where((on) => on).length,
      3,
    );
  });

  test('the list route is the nothing deleted state when empty', () async {
    final controller = await loadedList(sessions: emptyDeletedList);

    expect(controller.pageState, DeleteSleepState.nothingDeleted);
    expect(controller.isEmpty, isTrue);
    expect(controller.items, isEmpty);
  });

  test('a failed list read is the error state', () async {
    when(() => sleep.fetchDeleted()).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/sleep/deleted',
      ),
    );
    final controller = list();

    await controller.load();

    expect(controller.pageState, DeleteSleepState.error);
    expect(controller.listStatus.value, LoadStatus.failed);
  });

  test('the restore sheet restores and reads the list again', () async {
    final controller = await loadedList();
    controller.openRestore(controller.items.first);
    expect(controller.pageState, DeleteSleepState.restoreConfirm);
    when(() => sleep.restoreSession(sleepEditId)).thenAnswer((_) async {});
    var reads = 0;
    when(() => sleep.fetchDeleted()).thenAnswer((_) async {
      reads++;
      return oneDeletedLeft();
    });

    expect(await controller.restore(), isTrue);

    expect(controller.pageState, DeleteSleepState.restored);
    expect(controller.restored.value, isTrue);
    expect(controller.selected.value, isNull);
    expect(controller.count, 1);
    expect(reads, 1);
    verify(() => sleep.restoreSession(sleepEditId)).called(1);
  });

  test('a failed restore keeps the sheet open', () async {
    final controller = await loadedList();
    final item = controller.items.first;
    controller.openRestore(item);
    when(() => sleep.restoreSession(sleepEditId)).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.conflict,
        path: '/api/sleep/slp_01J/restore',
      ),
    );

    expect(await controller.restore(), isFalse);

    expect(controller.restoreFailed.value, isTrue);
    expect(controller.restored.value, isFalse);
    expect(controller.selected.value, same(item));
    expect(controller.pageState, DeleteSleepState.restoreConfirm);
    verifyNever(() => sleep.markChanged(any()));
  });

  test('retrying a failed restore sends the same session', () async {
    final controller = await loadedList();
    final item = controller.items.first;
    controller.openRestore(item);
    var calls = 0;
    when(() => sleep.restoreSession(sleepEditId)).thenAnswer((_) async {
      calls++;
      if (calls == 1) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/sleep/slp_01J/restore',
        );
      }
    });

    expect(await controller.restore(), isFalse);
    expect(controller.restoreFailed.value, isTrue);
    expect(controller.selected.value, same(item));

    expect(await controller.restore(), isTrue);
    expect(calls, 2);
    verify(() => sleep.restoreSession(sleepEditId)).called(2);
  });

  test('cancel and another selection leave a restoring session alone',
      () async {
    final controller = await loadedList();
    final item = controller.items.first;
    final pending = Completer<void>();
    when(
      () => sleep.restoreSession(sleepEditId),
    ).thenAnswer((_) => pending.future);
    controller.openRestore(item);

    final restoring = controller.restore();
    expect(controller.restoring.value, isTrue);

    controller.closeRestore();
    expect(controller.selected.value, same(item));
    controller.openRestore(controller.items.last);
    expect(controller.selected.value, same(item));

    pending.complete();
    expect(await restoring, isTrue);
  });

  test('a list restore drops the row before a failed reread', () async {
    final controller = await loadedList();
    final item = controller.items.first;
    controller.openRestore(item);
    when(() => sleep.restoreSession(item.id)).thenAnswer((_) async {});
    when(() => sleep.fetchDeleted()).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/sleep/deleted',
      ),
    );

    expect(await controller.restore(), isTrue);

    expect(controller.items.map((row) => row.id), [deletedNap().id]);
    expect(controller.count, 1);
    expect(controller.pageState, DeleteSleepState.restored);
    expect(controller.restored.value, isTrue);
    // The event carries the restored session's own day, not the list route's
    // null day key.
    verify(() => sleep.markChanged(sleepEditDayKey)).called(1);
  });

  test('closing the restore sheet clears the selection', () async {
    final controller = await loadedList();
    controller.openRestore(controller.items.first);

    controller.closeRestore();

    expect(controller.selected.value, isNull);
    expect(controller.pageState, DeleteSleepState.list);
  });

  test('an expired hold shows no days left', () async {
    final controller = await loadedList();
    final expired = DeletedSleep(
      id: 'slp_03M',
      deletedAt: DateTime.utc(2026, 11, 20, 9),
      restoreUntil: DateTime.utc(2026, 11, 27, 9),
    );

    expect(controller.daysLeft(expired), isNull);
    expect(controller.restoreDots(expired).where((on) => on), isEmpty);
  });

  test('a night read that lands after a delete is dropped', () async {
    final pending = Completer<SleepDaySummary>();
    when(
      () => trends.sleepDay(sleepEditDayKey),
    ).thenAnswer((_) => pending.future);
    when(() => sleep.deleteSession(sleepEditId)).thenAnswer((_) async {});
    final controller = night();
    final loading = controller.load();

    expect(await controller.delete(), isTrue);
    pending.complete(sleepEditSummary());
    await loading;

    expect(controller.summary.value, isNull);
    expect(controller.pageState, DeleteSleepState.deletedUndo);
  });

  test('a list answer that arrives after a newer read is dropped', () async {
    final first = Completer<DeletedSleepList>();
    final second = Completer<DeletedSleepList>();
    var reads = 0;
    when(() => sleep.fetchDeleted()).thenAnswer((_) {
      reads++;
      return reads == 1 ? first.future : second.future;
    });
    final controller = list();

    final older = controller.load();
    final newer = controller.load();
    second.complete(oneDeletedLeft());
    await newer;
    first.complete(deletedList());
    await older;

    expect(controller.count, 1);
  });
}
