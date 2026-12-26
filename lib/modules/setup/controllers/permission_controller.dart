import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/setup/setup_permissions.dart';

/// The Permission states drawn in OpenPencil.
enum SetupPermissionState { ask, requesting, granted, denied }

/// Setup step 3: ask the phone for the Nearby devices permission.
class PermissionController extends GetxController {
  PermissionController({required SetupPermissions permissions})
    : _permissions = permissions;

  final SetupPermissions _permissions;

  final state = SetupPermissionState.ask.obs;

  /// True when the last request did not run or its answer could not be read,
  /// so the person can only try again.
  final requestFailed = false.obs;

  /// Drops the answer of a read that a newer read or request replaced.
  int _reads = 0;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Shows what the phone says now: granted when allowed, denied when only
  /// the system settings can change it, ask when the dialog can still show.
  Future<void> load() => _read();

  /// Shows the OS dialog, then what the phone says about it.
  Future<void> allow() async {
    if (state.value == SetupPermissionState.requesting) return;
    _reads++;
    state.value = SetupPermissionState.requesting;
    requestFailed.value = false;
    var failed = false;
    try {
      await _permissions.requestNearby();
    } catch (error) {
      failed = true;
      _log('Setup permission request failed', error);
    }
    if (isClosed) return;
    if (!await _read()) {
      failed = true;
      if (isClosed) return;
      state.value = SetupPermissionState.ask;
    }
    requestFailed.value = failed && state.value == SetupPermissionState.ask;
  }

  Future<void> openSettings() async {
    try {
      await _permissions.openSettings();
    } catch (error) {
      _log('Setup settings could not open', error);
    }
  }

  /// Reads the permission again when the app comes back to the front. The
  /// system dialog also sends the app away and back, and its own request
  /// reads the answer.
  Future<void> refreshPermission() async {
    if (state.value == SetupPermissionState.requesting) return;
    if (await _read()) requestFailed.value = false;
  }

  /// Shows the phone's current answer; false when it could not be read.
  Future<bool> _read() async {
    final read = ++_reads;
    try {
      final status = await _permissions.nearbyStatus();
      if (isClosed || read != _reads) return true;
      state.value = switch (status) {
        SetupPermissionStatus.granted => SetupPermissionState.granted,
        SetupPermissionStatus.blocked => SetupPermissionState.denied,
        SetupPermissionStatus.askable => SetupPermissionState.ask,
      };
      return true;
    } catch (error) {
      _log('Setup permission read failed', error);
      return false;
    }
  }

  void _log(String message, Object error) =>
      AppLogger.instance.log(message, tag: 'setup', error: error);
}
