import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/number_style.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/app/data/services/storage/theme_service.dart';
import 'package:heliolytics/app/modules/appearance/controllers/appearance_controller.dart';

class _MemoryKeyStore implements AuthKeyStore {
  final values = <String, String>{};

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  late _MemoryKeyStore store;
  late NumberStyleStorage numberStyle;
  late ThemeService theme;

  setUp(() async {
    store = _MemoryKeyStore();
    numberStyle = await NumberStyleStorage(store).init();
    theme = await ThemeService(store).init();
  });

  AppearanceController newController() =>
      AppearanceController(numberStyle: numberStyle, theme: theme);

  test('starts on the numbers section with the stored choices', () {
    final controller = newController();

    expect(controller.pageState, AppearancePageState.numbers);
    expect(controller.numberStyle.value, NumberStyle.plain);
    expect(controller.themeMode.value, ThemeMode.system);
  });

  test('a number style change is stored and reported saved', () async {
    final controller = newController();

    await controller.selectStyle(NumberStyle.dots);

    expect(controller.pageState, AppearancePageState.saved);
    expect(controller.numberStyle.value, NumberStyle.dots);
    expect(store.values[NumberStyleStorage.storageKey], 'dots');
  });

  test('clearing the saved report shows the numbers section', () async {
    final controller = newController();
    await controller.selectStyle(NumberStyle.dots);

    controller.clearSaved();

    expect(controller.pageState, AppearancePageState.numbers);
  });

  test('a theme change is stored and reported saved', () async {
    final controller = newController();

    await controller.selectTheme(ThemeMode.dark);

    expect(controller.pageState, AppearancePageState.saved);
    expect(controller.themeMode.value, ThemeMode.dark);
    expect(store.values[ThemeService.storageKey], 'dark');

    controller.clearSaved();
    expect(controller.pageState, AppearancePageState.theme);
  });

  test('the stored choices survive a restart', () async {
    final controller = newController();
    await controller.selectStyle(NumberStyle.dots);
    await controller.selectTheme(ThemeMode.light);

    final restartedStyle = await NumberStyleStorage(store).init();
    final restartedTheme = await ThemeService(store).init();

    expect(restartedStyle.style.value, NumberStyle.dots);
    expect(restartedTheme.mode.value, ThemeMode.light);
  });

  test('tapping the chosen chip again reports no save', () async {
    final controller = newController();

    await controller.selectStyle(NumberStyle.plain);

    expect(controller.saved.value, isFalse);
    expect(controller.pageState, AppearancePageState.numbers);
  });

  test('tapping the chosen theme again reports no save', () async {
    final controller = newController();

    await controller.selectTheme(ThemeMode.system);

    expect(controller.saved.value, isFalse);
    expect(controller.pageState, AppearancePageState.theme);
  });
}
