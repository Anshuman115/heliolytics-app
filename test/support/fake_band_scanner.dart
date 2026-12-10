import 'dart:async';

import 'package:heliolytics/app/data/services/strap/link/band_scanner.dart';

/// A scanner a test drives: each window stays open until [closeWindow].
class FakeBandScanner implements BandScanner {
  FakeBandScanner();

  final windows = <Duration>[];
  int stops = 0;
  Object? failure;
  Completer<void>? _window;
  final _results = StreamController<List<BandScanHit>>.broadcast();

  @override
  Stream<List<BandScanHit>> get results => _results.stream;

  @override
  Future<void> start({required Duration window}) {
    windows.add(window);
    final pending = Completer<void>();
    _window = pending;
    final thrown = failure;
    if (thrown != null) {
      pending.completeError(thrown);
      failure = null;
    }
    return pending.future;
  }

  @override
  Future<void> stop() async => stops++;

  void emit(List<BandScanHit> hits) => _results.add(hits);

  /// Ends the open discovery window.
  void closeWindow() {
    final pending = _window;
    _window = null;
    if (pending != null && !pending.isCompleted) pending.complete();
  }

  Future<void> dispose() => _results.close();
}
