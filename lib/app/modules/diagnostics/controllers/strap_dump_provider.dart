import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:share_plus/share_plus.dart';

enum DumpPhase { idle, connecting, fetching, done, error }

class DumpState {
  final DumpPhase phase;
  final int currentIndex;
  final int totalCodes;
  final String currentCode;
  final String? dumpDir;
  final String? errorMessage;
  final List<String> logs;
  final Map<String, int> codeBytes;

  const DumpState({
    this.phase = DumpPhase.idle,
    this.currentIndex = 0,
    this.totalCodes = dumpTypeCodeCount,
    this.currentCode = '',
    this.dumpDir,
    this.errorMessage,
    this.logs = const [],
    this.codeBytes = const {},
  });

  double get progress =>
      totalCodes > 0 ? (currentIndex + 1) / totalCodes : 0.0;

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
      final result = await ref
          .read(bandSessionProvider.notifier)
          .withLink(BandSessionOp.dump, (link) async {
            state = state.copyWith(phase: DumpPhase.fetching);
            final mac = await ref.read(authKeyStorageProvider).readMac();
            link.logTap = _log;
            try {
              return await StrapDumpService(log: _log).runDump(
                link: link,
                mac: mac ?? '',
                onProgress: (index, total, code) {
                  state = state.copyWith(
                    currentIndex: index,
                    totalCodes: total,
                    currentCode: code,
                    logs: List.of(_lines),
                  );
                },
              );
            } finally {
              link.logTap = null;
            }
          });

      await _saveLogFile(result.dumpDir);

      state = state.copyWith(
        phase: DumpPhase.done,
        dumpDir: result.dumpDir,
        codeBytes: result.codeBytes,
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

  Future<void> _saveLogFile(String dumpDir) async {
    try {
      final logFile = File('$dumpDir/dump_log.txt');
      await logFile.writeAsString(_lines.join('\n'));
      _log('Logs saved to dump_log.txt');
    } catch (e) {
      _log('Failed to save log file: $e');
    }
  }

  Future<void> shareDump() async {
    final dir = state.dumpDir;
    if (dir == null) return;

    final files = Directory(dir)
        .listSync()
        .whereType<File>()
        .map((f) => XFile(f.path))
        .toList();

    if (files.isEmpty) return;

    await Share.shareXFiles(
      files,
      text: 'Heliolytics raw strap dump',
    );
  }

  /// Shares only the log; works for a failed or partial dump.
  Future<void> shareLogs() async {
    final dir = state.dumpDir;

    if (dir != null) {
      await _saveLogFile(dir);
      final logFile = File('$dir/dump_log.txt');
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
