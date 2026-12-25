import 'dart:io';

import 'package:get/get.dart';
import 'package:ota_update/ota_update.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/app_release.dart';

/// Why a download or install stopped.
enum UpdateFailure {
  download,
  checksum,
  noSpace,

  /// The installed app is signed with another key.
  signature,
  install,

  /// The plugin is still busy with an earlier download.
  busy,
}

enum UpdateStep { downloading, installing, installed, cancelled, failed }

class UpdateEvent {
  const UpdateEvent(this.step, {this.progress, this.failure});

  final UpdateStep step;

  /// Download progress from 0 to 1.
  final double? progress;
  final UpdateFailure? failure;
}

/// Downloads a release APK to app-private storage, checks its SHA-256 and
/// opens Android's installer, all through `ota_update`.
class AppUpdateService extends GetxService {
  AppUpdateService({
    OtaUpdate Function()? ota,
    Future<Directory> Function()? supportDirectory,
    Future<bool> Function()? installAllowed,
    Future<bool> Function()? askToAllowInstalls,
  }) : _ota = ota ?? OtaUpdate.new,
       _supportDirectory = supportDirectory ?? getApplicationSupportDirectory,
       _installAllowed =
           installAllowed ??
           (() => Permission.requestInstallPackages.isGranted),
       _askToAllowInstalls =
           askToAllowInstalls ??
           (() async =>
               (await Permission.requestInstallPackages.request()).isGranted);

  /// The folder `ota_update` downloads into, under the app's files directory.
  static const String folder = 'ota_update';
  static const String fileName = 'heliolytics-update.apk';

  final OtaUpdate Function() _ota;
  final Future<Directory> Function() _supportDirectory;
  final Future<bool> Function() _installAllowed;
  final Future<bool> Function() _askToAllowInstalls;

  Future<bool> installAllowed() => _installAllowed();

  /// Opens Android's "allow from this source" setting and reads the answer on
  /// return.
  Future<bool> askToAllowInstalls() => _askToAllowInstalls();

  /// Every ending but a successful install deletes the download.
  Stream<UpdateEvent> install(AppRelease release) => _ota()
      .execute(
        release.apkUrl!,
        destinationFilename: fileName,
        sha256checksum: release.sha256,
        usePackageInstaller: true,
      )
      .asyncMap(_follow);

  Future<UpdateEvent> _follow(OtaEvent event) async {
    final update = _read(event);
    if (update.failure == UpdateFailure.busy) await _ota().cancel();
    if (update.step == UpdateStep.failed ||
        update.step == UpdateStep.cancelled) {
      AppLogger.instance.log(
        'Update stopped: ${event.status.name}',
        tag: 'updates',
        error: event.value,
      );
      await clear();
    }
    return update;
  }

  Future<void> cancel() async {
    await _ota().cancel();
    await clear();
  }

  /// Deletes any downloaded APK: one left by a killed app, or already
  /// installed.
  Future<void> clear() async {
    try {
      final support = await _supportDirectory();
      final downloads = Directory('${support.path}/$folder');
      if (await downloads.exists()) await downloads.delete(recursive: true);
    } catch (error) {
      AppLogger.instance.log(
        'Update download not deleted',
        tag: 'updates',
        error: error,
      );
    }
  }

  static UpdateEvent _read(OtaEvent event) {
    final message = event.value ?? '';
    return switch (event.status) {
      OtaStatus.DOWNLOADING => UpdateEvent(
        UpdateStep.downloading,
        progress: (int.tryParse(message) ?? 0).clamp(0, 100) / 100,
      ),
      OtaStatus.INSTALLING => const UpdateEvent(UpdateStep.installing),
      OtaStatus.INSTALLATION_DONE => const UpdateEvent(UpdateStep.installed),
      OtaStatus.CANCELED => const UpdateEvent(UpdateStep.cancelled),
      OtaStatus.CHECKSUM_ERROR => const UpdateEvent(
        UpdateStep.failed,
        failure: UpdateFailure.checksum,
      ),
      // ota_update 7.1.0 lists these two in the opposite order in Dart and
      // Java, so each arrives under the other's name.
      OtaStatus.ALREADY_RUNNING_ERROR => _installEnd(message),
      OtaStatus.INSTALLATION_ERROR => const UpdateEvent(
        UpdateStep.failed,
        failure: UpdateFailure.busy,
      ),
      _ => UpdateEvent(
        UpdateStep.failed,
        failure: _noSpace.hasMatch(message)
            ? UpdateFailure.noSpace
            : UpdateFailure.download,
      ),
    };
  }

  static final RegExp _noSpace = RegExp(
    'ENOSPC|INSUFFICIENT_STORAGE|no space left|not enough space',
    caseSensitive: false,
  );

  /// `ota_update` passes on only Android's status message. Cancel on Android's
  /// dialog is no failure.
  static UpdateEvent _installEnd(String message) =>
      message.contains('INSTALL_FAILED_ABORTED')
      ? const UpdateEvent(UpdateStep.cancelled)
      : UpdateEvent(UpdateStep.failed, failure: _installFailure(message));

  static UpdateFailure _installFailure(String message) {
    if (_noSpace.hasMatch(message)) return UpdateFailure.noSpace;
    if (message.contains('UPDATE_INCOMPATIBLE') ||
        message.contains('INCONSISTENT_CERTIFICATES') ||
        message.contains('signatures do not match')) {
      return UpdateFailure.signature;
    }
    return UpdateFailure.install;
  }
}
