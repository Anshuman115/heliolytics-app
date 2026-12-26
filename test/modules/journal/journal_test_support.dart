// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/journal.dart';
import 'package:heliolytics/data/services/ai/journal_service.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/storage/journal_draft_storage.dart';
import 'package:heliolytics/modules/journal/controllers/journal_controller.dart';
import 'package:heliolytics/modules/journal/controllers/journal_day_controller.dart';
import 'package:heliolytics/modules/journal/controllers/journal_entry_controller.dart';

import '../../support/memory_settings.dart';
import '../../support/test_server.dart';

class MockJournal extends Mock implements JournalService {}

final noAnswer = DioException(
  requestOptions: RequestOptions(),
  type: DioExceptionType.connectionError,
);

/// A server that keeps notes in memory, behind the journal's service.
class JournalFixture {
  JournalFixture() {
    registerFallbackValue(const JournalDay(dayKey: '2026-11-30'));
    for (final lifecycle in [() => service.onStart, () => service.onDelete]) {
      when(lifecycle).thenReturn(InternalFinalCallback<void>(callback: () {}));
    }
    when(() => service.changes).thenAnswer((_) => changes.stream);
    when(() => service.fetchDay(any())).thenAnswer((invocation) async {
      final dayKey = invocation.positionalArguments.single as String;
      await null;
      if (reads[dayKey] case final waiting?) return waiting.future;
      if (readError case final error?) throw error;
      if (savedCopy case final copy?) {
        connectivity.markSavedCopy(DateTime(2026, 11, 29));
        return Journal(days: [copy]);
      }
      connectivity.markNetworkReply();
      return Journal(days: [?stored[dayKey]], ownTags: ownTags);
    });
    when(
      () => service.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async {
      if (readError case final error?) throw error;
      return Journal(days: stored.values.toList(), ownTags: ownTags);
    });
    when(() => service.fetchEffects()).thenAnswer((_) async {
      if (effectsError case final error?) throw error;
      return effects;
    });
    when(() => service.save(any())).thenAnswer((invocation) async {
      final day = invocation.positionalArguments.single as JournalDay;
      sent.add(day);
      if (saving case final waiting?) await waiting.future;
      if (saveError case final error?) throw error;
      if (day.isEmpty) {
        stored.remove(day.dayKey);
      } else {
        stored[day.dayKey] = day;
      }
      changes.add(day);
    });
  }

  final MockJournal service = MockJournal();
  final StreamController<JournalDay> changes =
      StreamController<JournalDay>.broadcast();
  final ServerConnection server = testServer();
  late final JournalDraftStorage drafts = JournalDraftStorage(
    testSettings,
    server,
  );

  final Map<String, JournalDay> stored = {};
  List<String> ownTags = [];
  JournalEffects effects = const JournalEffects();

  /// Reads of a day that wait for the test.
  final Map<String, Completer<Journal>> reads = {};
  Completer<void>? saving;
  Object? readError;

  /// What the phone kept of a day, served while the server cannot be reached.
  JournalDay? savedCopy;
  Object? effectsError;
  Object? saveError;
  bool offline = false;

  final List<JournalDay> sent = [];

  late final ConnectivityState connectivity = ConnectivityState(
    check: () async => [
      if (offline) ConnectivityResult.none else ConnectivityResult.wifi,
    ],
  );

  void store(String dayKey, {List<String> tags = const [], String text = ''}) =>
      stored[dayKey] = JournalDay(dayKey: dayKey, tags: tags, text: text);

  JournalEntryController entry(String dayKey, {JournalDay? known}) =>
      JournalEntryController(
        dayKey: dayKey,
        known: known,
        service: service,
        drafts: drafts,
        connectivity: connectivity,
      )..onStart();

  JournalDayController row(RxString day) => JournalDayController(
    service: service,
    drafts: drafts,
    connectivity: connectivity,
    day: day,
  );

  JournalController page({String today = '2026-11-30'}) => JournalController(
    service: service,
    drafts: drafts,
    connectivity: connectivity,
    today: today.obs,
  );

  /// Registers what the sheet finds for itself.
  void register() {
    Get.put<JournalService>(service);
    Get.put(drafts);
    Get.put(connectivity);
  }
}
