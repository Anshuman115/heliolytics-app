import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/briefs.dart';
import 'package:heliolytics/data/services/ai/briefs_service.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';

/// Today's briefs. A read that fails leaves nothing to draw, and a brief that
/// is still being written is asked for three more times.
class TodayBriefsController extends GetxController {
  TodayBriefsController({
    required BriefsService service,
    required ConnectivityState connectivity,
    required RxString today,
    required Rx<SyncRunSnapshot> syncRun,
  }) : _service = service,
       _connectivity = connectivity,
       _today = today,
       _syncRun = syncRun;

  /// The waits before each further read while the server writes.
  static const List<Duration> retryAfter = [
    Duration(seconds: 5),
    Duration(seconds: 10),
    Duration(seconds: 20),
  ];

  final BriefsService _service;
  final ConnectivityState _connectivity;
  final RxString _today;
  final Rx<SyncRunSnapshot> _syncRun;

  final Rxn<Briefs> _briefs = Rxn<Briefs>();

  /// True while a brief is being written and will be asked for again.
  final RxBool _waiting = false.obs;

  Worker? _newDay;
  Worker? _synced;
  StreamSubscription<void>? _regained;
  Timer? _next;
  int _reads = 0;

  String? get morning => _briefs.value?.morning?.text;

  String? get week => _briefs.value?.week?.text;

  bool get writingMorning => _waiting.value && morning == null;

  @override
  void onInit() {
    super.onInit();
    _newDay = ever<String>(_today, (_) {
      _briefs.value = null;
      _waiting.value = false;
      load();
    });
    // A new night gives a new brief.
    _synced = ever<SyncRunSnapshot>(_syncRun, (run) {
      if (run.hasEnded && run.outcome is SyncAccepted) load();
    });
    _regained = _connectivity.connectionRegained.listen((_) => load());
    load();
  }

  @override
  void onClose() {
    _reads++;
    _next?.cancel();
    _newDay?.dispose();
    _synced?.dispose();
    unawaited(_regained?.cancel());
    super.onClose();
  }

  /// Reads the briefs from the start of the waits.
  void load() {
    _next?.cancel();
    unawaited(_read(0));
  }

  /// Reads again on a visit to the tab, unless a further read is on its way.
  void refreshOnVisit() {
    if (!_waiting.value) load();
  }

  Future<void> _read(int attempt) async {
    final read = ++_reads;
    try {
      final briefs = await _service.fetchDay(_today.value);
      if (read != _reads) return;
      _briefs.value = briefs;
      _waiting.value = briefs.writing && attempt < retryAfter.length;
    } catch (error) {
      if (read != _reads) return;
      _waiting.value = false;
      if (error is ApiException && error.isUnservedRoute) {
        _briefs.value = null;
        return;
      }
      AppLogger.instance.log('Today briefs failed', tag: 'today', error: error);
    }
    if (_waiting.value) {
      _next = Timer(retryAfter[attempt], () => unawaited(_read(attempt + 1)));
    }
  }
}
