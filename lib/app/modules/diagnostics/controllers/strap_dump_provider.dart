import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/data/services/app/app_version_service.dart';
import 'package:heliolytics/app/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

enum DumpPhase { idle, connecting, fetching, done, error }

class DumpState {
  final DumpPhase phase;
  final int currentIndex;
  final int totalCodes;
  final String currentCode;

  /// The zip the finished dump wrote.
  final String? dumpDir;
  final String? errorMessage;
  final List<String> logs;
  final Map<String, int> codeBytes;

  const DumpState({
    this.phase = DumpPhase.idle,
    this.currentIndex = 0,
    this.totalCodes = 0,
    this.currentCode = '',
    this.dumpDir,
    this.errorMessage,
    this.logs = const [],
    this.codeBytes = const {},
  });

  double get progress => totalCodes > 0 ? currentIndex / totalCodes : 0.0;

  bool get isBusy =>
      phase == DumpPhase.fetching || phase == DumpPhase.connecting;

  DumpState copyWith({
    DumpPhase? phase,
    int? currentIndex,
    int? totalCodes,
    String? currentCode,
    String? dumpDir,
    String? errorMessage,
    Map<String, int>? codeBytes,
    List<String>? logs,
  }) =>
      DumpState(
        phase: phase ?? this.phase,
        currentIndex: currentIndex ?? this.currentIndex,
        totalCodes: totalCodes ?? this.totalCodes,
        currentCode: currentCode ?? this.currentCode,
        dumpDir: dumpDir ?? this.dumpDir,
        errorMessage: errorMessage ?? this.errorMessage,
        codeBytes: codeBytes ?? this.codeBytes,
        logs: logs ?? this.logs,
      );
}

class StrapDumpNotifier extends Notifier<DumpState> {
  @override
  DumpState build() => const DumpState();

  /// Every line of the current dump. Transport lines arrive at BLE rate, so
  /// the state gets a copy on progress rather than per line.
  final _lines = <String>[];

  void _log(String msg) => _lines.add(msg);

  Future<void> startDump() async {
    if (state.isBusy) return;

    _lines.clear();
    state = const DumpState(phase: DumpPhase.connecting);

    try {
      final result = await StrapDumpService(
        band: ref.read(bandSessionServiceProvider),
        appVersion: () => Get.find<AppVersionService>().label,
        log: _log,
      ).run(
        onProgress: (progress) {
          state = state.copyWith(
            phase: DumpPhase.fetching,
            currentIndex: progress.typesDone,
            totalCodes: progress.typesTotal,
            currentCode: progress.code ?? '',
            logs: List.of(_lines),
          );
        },
      );

      await _saveLogFile(result.zipPath);

      final stop = result.stop;
      state = state.copyWith(
        phase: stop == null ? DumpPhase.done : DumpPhase.error,
        dumpDir: result.zipPath,
        codeBytes: result.codeBytes,
        errorMessage: stop == null
            ? null
            : 'Stopped at ${stop.atType ?? 'start'} (${stop.reason.name}). '
                  'The partial zip is kept.',
        logs: List.of(_lines),
      );
    } catch (e) {
      _log('ERROR: $e');
      state = state.copyWith(
        phase: DumpPhase.error,
        errorMessage: e.toString(),
        logs: List.of(_lines),
      );
    }
  }

  Future<void> _saveLogFile(String zipPath) async {
    try {
      final logFile = File(p.join(p.dirname(zipPath), 'dump_log.txt'));
      await logFile.writeAsString(_lines.join('\n'));
      _log('Logs saved to dump_log.txt');
    } catch (e) {
      _log('Failed to save log file: $e');
    }
  }

  Future<void> shareDump() async {
    final zip = state.dumpDir;
    if (zip == null) return;

    await Share.shareXFiles(
      [XFile(zip)],
      text: 'Heliolytics raw strap dump',
    );
  }

  /// Shares only the log; works for a failed or partial dump.
  Future<void> shareLogs() async {
    final zip = state.dumpDir;

    if (zip != null) {
      await _saveLogFile(zip);
      final logFile = File(p.join(p.dirname(zip), 'dump_log.txt'));
      if (await logFile.exists()) {
        await Share.shareXFiles(
          [XFile(logFile.path)],
          text: 'Heliolytics dump log',
        );
        return;
      }
    }

    if (_lines.isNotEmpty) {
      await Share.share(_lines.join('\n'), subject: 'Heliolytics dump log');
    }
  }
}

final strapDumpProvider =
    NotifierProvider<StrapDumpNotifier, DumpState>(StrapDumpNotifier.new);
