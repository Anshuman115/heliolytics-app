// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/storage/theme_service.dart';

import '../../../../support/memory_store.dart';

void main() {
  test('the choice defaults to system and survives a restart', () async {
    final store = MemoryStore();

    final first = await ThemeService(store).init();
    expect(first.mode.value, ThemeMode.system);

    await first.setMode(ThemeMode.dark);
    expect(first.mode.value, ThemeMode.dark);
    expect(store.data[ThemeService.storageKey], 'dark');

    final restarted = await ThemeService(store).init();
    expect(restarted.mode.value, ThemeMode.dark);

    await restarted.setMode(ThemeMode.light);
    final restartedAgain = await ThemeService(store).init();
    expect(restartedAgain.mode.value, ThemeMode.light);
  });

  test('an unknown stored value follows the system', () async {
    final store = MemoryStore()..data[ThemeService.storageKey] = 'sepia';

    final service = await ThemeService(store).init();

    expect(service.mode.value, ThemeMode.system);
  });
}
