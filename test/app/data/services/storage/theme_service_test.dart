// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/services/storage/theme_service.dart';

import '../../../../support/memory_settings.dart';

void main() {
  test('the choice defaults to system and survives a restart', () async {
    final settings = await openMemorySettings();

    final first = ThemeService(settings);
    expect(first.mode.value, ThemeMode.system);

    await first.setMode(ThemeMode.dark);
    expect(first.mode.value, ThemeMode.dark);
    expect(settings.getString(ThemeService.storageKey), 'dark');

    final restarted = ThemeService(await SettingsStore.open());
    expect(restarted.mode.value, ThemeMode.dark);

    await restarted.setMode(ThemeMode.light);
    final restartedAgain = ThemeService(await SettingsStore.open());
    expect(restartedAgain.mode.value, ThemeMode.light);
  });

  test('an unknown stored value follows the system', () async {
    final service = ThemeService(
      await openMemorySettings({ThemeService.storageKey: 'sepia'}),
    );

    expect(service.mode.value, ThemeMode.system);
  });
}
