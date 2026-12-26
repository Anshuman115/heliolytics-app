import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/journal.dart';
import 'package:heliolytics/data/services/ai/journal_service.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/storage/journal_draft_storage.dart';

/// The journal row on Today: the note of the day the owner has selected there.
class JournalDayController extends GetxController {
  JournalDayController({
    required JournalService service,
    required JournalDraftStorage drafts,
    required ConnectivityState connectivity,
    required this.day,
  }) : _service = service,
       _drafts = drafts,
       _connectivity = connectivity;

  final JournalService _service;
  final JournalDraftStorage _drafts;
  final ConnectivityState _connectivity;

  /// The day Today shows as selected.
  final RxString day;

  /// The stored note of [day]; null until it is read.
  final Rxn<JournalDay> stored = Rxn<JournalDay>();

  /// False once the server answered that it has no journal.
  final RxBool available = true.obs;

  Worker? _newDay;
  StreamSubscription<JournalDay>? _saved;
  StreamSubscription<void>? _regained;

  /// Counts reads and saves, so an older reply never replaces a newer note.
  int _revision = 0;

  /// What the row draws: the unsaved note first.
  JournalDay? get note => _drafts.drafts[day.value]?.note ?? stored.value;

  bool get unsaved => _drafts.drafts.containsKey(day.value);

  @override
  void onInit() {
    super.onInit();
    _newDay = ever<String>(day, (_) {
      stored.value = null;
      unawaited(load());
    });
    _saved = _service.changes.listen((saved) {
      if (saved.dayKey != day.value) return;
      _revision++;
      stored.value = saved;
    });
    _regained = _connectivity.connectionRegained.listen((_) => retryLoad());
    unawaited(load());
  }

  @override
  void onClose() {
    _revision++;
    _newDay?.dispose();
    unawaited(_saved?.cancel());
    unawaited(_regained?.cancel());
    super.onClose();
  }

  Future<void> load() async {
    final revision = ++_revision;
    final dayKey = day.value;
    try {
      final read = (await _service.fetchDay(dayKey)).day(dayKey);
      if (revision != _revision) return;
      stored.value = read;
      available.value = true;
      await _drafts.settle(read);
    } catch (error) {
      if (revision != _revision) return;
      if (error is ApiException && error.isUnservedRoute) {
        available.value = false;
        return;
      }
      AppLogger.instance.log(
        'Journal day failed',
        tag: 'journal',
        error: error,
      );
    }
  }

  /// Reads the day again when it could not be read before.
  void retryLoad() {
    if (stored.value == null) unawaited(load());
  }
}
