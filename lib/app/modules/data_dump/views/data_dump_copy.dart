import 'package:heliolytics/app/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/app/modules/data_dump/controllers/data_dump_controller.dart';

/// The words the Data dump page draws.
abstract final class DataDumpCopy {
  static const String backTitle = 'Data dump';

  // Ready.
  static const List<String> readyTitle = ['Save a', 'data dump'];
  static const String readyLine =
      'A private copy of everything the strap holds.';
  static const String readyHint = 'It never uploads and never moves your sync.';
  static const String readyNote = 'for the record';
  static const String keepsCaption = 'WHAT IT KEEPS';
  static const String start = 'Start dump';
  static const String skip = 'Skip';

  // Saving.
  static const List<String> savingTitle = ['Saving', 'your dump'];
  static const String savingHint = 'Keep the strap close and the app open.';
  static const String savingAction = 'Saving dump…';
  static const String connecting = 'Connecting to the strap.';
  static const String stop = 'Stop';
  static const String stopping = 'Stopping…';

  // Saved.
  static const List<String> savedTitle = ['Dump', 'saved'];
  static const String savedLine = 'Kept on this phone only.';
  static const String savedNote = 'all yours';
  static const String keptCaption = 'WHAT IT KEPT';
  static const String export = 'Export';
  static const String continueSetup = 'Continue setup';
  static const String exportFailed =
      'The share sheet did not open. Try Export again.';

  // Stopped.
  static const List<String> stoppedTitle = ['Dump', 'stopped'];
  static const String tryAgain = 'Try again';
  static const String exportSaved = 'Export what was saved';
  static const String readIsKept = 'What was read is kept.';

  // Tile labels.
  static const String tileUploads = 'uploads';
  static const String tileHistory = 'history';
  static const String tilePhone = 'Phone';
  static const String tileOnly = 'only';
  static const String tileTypes = 'types';
  static const String tileMbRaw = 'MB raw';
  static const String tileMbZipped = 'MB zipped';
  static const String tileMbSoFar = 'MB so far';

  static String ofTypes(int total) => 'of $total types';

  /// Caption of the types-read tile of a finished dump; `types` when the
  /// strap's advertised list could not be read.
  static String ofOffered(int? offered) =>
      offered == null ? tileTypes : 'of $offered offered';

  /// `Reading type 0x07, page 12.`
  static String reading({required String? code, required int page}) {
    if (code == null) return connecting;
    return page == 0
        ? 'Reading type $code.'
        : 'Reading type $code, page $page.';
  }

  /// The size tile's figure: one decimal under 10 MB, whole above.
  static String megabytes(int bytes) {
    final mb = bytes / 1000000;
    return mb < 10 ? mb.toStringAsFixed(1) : mb.round().toString();
  }

  /// `Cut short: 0x07 and 0x2C. Their bytes are kept.`
  static String cutShort(List<DumpTypeRecord> types) {
    final codes = [for (final t in types) t.code];
    final named = codes.length <= 3
        ? codes
        : [...codes.take(2), '${codes.length - 2} more'];
    final list = named.length == 1
        ? named.single
        : '${named.sublist(0, named.length - 1).join(', ')} and ${named.last}';
    return 'Cut short: $list. Their bytes are kept.';
  }

  /// The line under the title of a stopped dump.
  static String stoppedLine(DataDumpStop stop, {String? at, String? message}) {
    final where = at == null ? '' : ' at type $at';
    return switch (stop) {
      DataDumpStop.disconnected => 'The strap disconnected$where.',
      DataDumpStop.fastCharge => 'The strap is fast charging$where.',
      DataDumpStop.userStopped => 'You stopped the dump$where.',
      DataDumpStop.leaseBusy => 'The strap is busy with another job.',
      DataDumpStop.failed => message ?? 'The dump could not be saved.',
    };
  }

  /// The second line of a stopped dump: what is kept and what to do.
  static String stoppedHint(DataDumpStop stop, {required bool kept}) =>
      switch (stop) {
        DataDumpStop.disconnected => '$readIsKept Try again near the phone.',
        DataDumpStop.fastCharge =>
          '$readIsKept Unplug the charger and try again.',
        DataDumpStop.userStopped => readIsKept,
        DataDumpStop.leaseBusy =>
          'Nothing was read. Wait for it to finish, then try again.',
        DataDumpStop.failed =>
          kept
              ? '$readIsKept Try again near the phone.'
              : 'Nothing was kept. Try again near the phone.',
      };

  /// The hand note of a stopped dump.
  static String stoppedNote(DataDumpStop stop) => switch (stop) {
    DataDumpStop.disconnected || DataDumpStop.failed => 'close by',
    DataDumpStop.fastCharge => 'unplug it',
    DataDumpStop.leaseBusy => 'one at a time',
    DataDumpStop.userStopped => 'your call',
  };
}
