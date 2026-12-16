import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/setup/setup_permissions.dart';

/// The Permission states drawn in OpenPencil.
enum SetupPermissionState { ask, requesting, granted, denied }

/// Setup step 3: ask the phone for the Nearby devices permission.
class PermissionController extends GetxController {
  PermissionController({required SetupPermissions permissions})
    : _permissions = permissions;

  final SetupPermissions _permissions;

  final state = SetupPermissionState.ask.obs;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Shows what the phone says now: granted when allowed, denied when only
  /// the system settings can change it, ask when the dialog can still show.
  Future<void> load() async {
    try {
      final status = await _permissions.nearbyStatus();
      if (isClosed) return;
      state.value = switch (status) {
        SetupPermissionStatus.granted => SetupPermissionState.granted,
        SetupPermissionStatus.blocked => SetupPermissionState.denied,
        SetupPermissionStatus.askable => SetupPermissionState.ask,
      };
    } catch (error) {
      AppLogger.instance.log(
        'Setup permission read failed',
        tag: 'setup',
        error: error,
      );
    }
  }

  /// Shows the OS dialog. A refused request leaves the step denied.
  Future<void> allow() async {
    if (state.value == SetupPermissionState.requesting) return;
    state.value = SetupPermissionState.requesting;
    try {
      await _permissions.requestNearby();
      final status = await _permissions.nearbyStatus();
      if (isClosed) return;
      state.value = status == SetupPermissionStatus.granted
          ? SetupPermissionState.granted
          : SetupPermissionState.denied;
    } catch (error) {
      AppLogger.instance.log(
        'Setup permission request failed',
        tag: 'setup',
        error: error,
      );
      if (isClosed) return;
      state.value = SetupPermissionState.denied;
    }
  }

  Future<void> openSettings() async {
    try {
      await _permissions.openSettings();
    } catch (error) {
      AppLogger.instance.log(
        'Setup settings could not open',
        tag: 'setup',
        error: error,
      );
    }
  }

  /// Reads the permission again when the app returns from the settings app.
  Future<void> refreshPermission() async {
    try {
      final status = await _permissions.nearbyStatus();
      if (isClosed) return;
      if (status == SetupPermissionStatus.granted) {
        state.value = SetupPermissionState.granted;
      }
    } catch (error) {
      AppLogger.instance.log(
        'Setup permission read failed',
        tag: 'setup',
        error: error,
      );
    }
  }
}
