import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/journal.dart';
import 'package:heliolytics/data/services/ai/journal_service.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/storage/journal_draft_storage.dart';

/// The Journal page: what tends to follow each tag, then the past notes. The
/// two are read apart, so one that fails leaves the other.
class JournalController extends GetxController {
  JournalController({
    required JournalService service,
    required JournalDraftStorage drafts,
    required ConnectivityState connectivity,
    required RxString today,
  }) : _service = service,
       _drafts = drafts,
       _connectivity = connectivity,
       _today = today;

  final JournalService _service;
  final JournalDraftStorage _drafts;
  final ConnectivityState _connectivity;
  final RxString _today;

  final Rx<LoadStatus> notesStatus = LoadStatus.loading.obs;
  final Rx<LoadStatus> effectsStatus = LoadStatus.loading.obs;
  final Rxn<Object> notesError = Rxn<Object>();
  final Rxn<JournalEffects> effects = Rxn<JournalEffects>();
  final RxMap<String, JournalDay> _stored = <String, JournalDay>{}.obs;

  StreamSubscription<JournalDay>? _saved;
  int _notesRead = 0;
  int _effectsRead = 0;

  String get todayKey => _today.value;

  bool get offline => _connectivity.offline.value;

  /// The stored note of [dayKey]; null when it is not one of the days read.
  JournalDay? stored(String dayKey) => _stored[dayKey];

  bool isUnsaved(String dayKey) => _drafts.drafts.containsKey(dayKey);

  /// Every day with a note, newest first, unsaved notes in place of stored
  /// ones.
  List<JournalDay> get notes {
    final byDay = {
      ..._stored,
      for (final draft in _drafts.drafts.values) draft.note.dayKey: draft.note,
    };
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final day in days) byDay[day]!];
  }

  @override
  void onInit() {
    super.onInit();
    _saved = _service.changes.listen((day) {
      _notesRead++;
      if (day.isEmpty) {
        _stored.remove(day.dayKey);
      } else {
        _stored[day.dayKey] = day;
      }
      if (notesStatus.value != LoadStatus.ready) unawaited(loadNotes());
      unawaited(loadEffects());
    });
    load();
  }

  @override
  void onClose() {
    _notesRead++;
    _effectsRead++;
    unawaited(_saved?.cancel());
    super.onClose();
  }

  void load() {
    unawaited(loadNotes());
    unawaited(loadEffects());
  }

  Future<void> loadNotes() async {
    final read = ++_notesRead;
    if (_stored.isEmpty) notesStatus.value = LoadStatus.loading;
    try {
      final to = _today.value;
      final journal = await _service.fetchRange(
        from: shiftDayKey(to, 1 - JournalService.maxRangeDays),
        to: to,
      );
      if (read != _notesRead) return;
      _stored.assignAll({for (final day in journal.days) day.dayKey: day});
      notesStatus.value = LoadStatus.ready;
      for (final day in journal.days) {
        await _drafts.settle(day);
      }
    } catch (error) {
      if (read != _notesRead) return;
      notesError.value = error;
      notesStatus.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Journal notes failed',
        tag: 'journal',
        error: error,
      );
    }
  }

  Future<void> loadEffects() async {
    final read = ++_effectsRead;
    if (effects.value == null) effectsStatus.value = LoadStatus.loading;
    try {
      final result = await _service.fetchEffects();
      if (read != _effectsRead) return;
      effects.value = result;
      effectsStatus.value = LoadStatus.ready;
    } catch (error) {
      if (read != _effectsRead) return;
      effectsStatus.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Journal effects failed',
        tag: 'journal',
        error: error,
      );
    }
  }
}
