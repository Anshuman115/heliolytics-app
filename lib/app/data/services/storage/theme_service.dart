// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// The user's Light, Dark or System appearance choice.
///
/// Screens switch the app theme from [mode]; the choice is stored with the
/// settings store.
class ThemeService extends GetxService {
  ThemeService(this._store)
    : mode = Rx(toThemeMode(_store.getString(storageKey)));

  final SettingsStore _store;

  static const String storageKey = 'theme_mode';

  final Rx<ThemeMode> mode;

  Future<void> setMode(ThemeMode value) async {
    await _store.set(storageKey, toStorageValue(value));
    mode.value = value;
  }

  /// Unknown or missing stored values follow the system.
  static ThemeMode toThemeMode(String? value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static String toStorageValue(ThemeMode value) {
    switch (value) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }
}
