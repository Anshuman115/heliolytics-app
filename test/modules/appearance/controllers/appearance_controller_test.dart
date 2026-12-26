import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';


import 'package:heliolytics/data/models/number_style.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/data/services/storage/theme_service.dart';
import 'package:heliolytics/modules/appearance/controllers/appearance_controller.dart';
import '../../../support/haptics_support.dart';
import '../../../support/memory_settings.dart';

void main() {
  late SettingsStore store;
  late NumberStyleStorage numberStyle;
  late ThemeService theme;

  setUp(() async {
    store = testSettings;
    numberStyle = NumberStyleStorage(store);
    theme = ThemeService(store);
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
    expect(store.getString(NumberStyleStorage.storageKey), 'dots');
  });

  test('only a changed style or theme is felt, once each', () async {
    final felt = recordHaptics();
    final controller = newController();

    await controller.selectStyle(NumberStyle.plain);
    await controller.selectTheme(ThemeMode.system);
    expect(felt, isEmpty);

    await controller.selectStyle(NumberStyle.dots);
    await controller.selectStyle(NumberStyle.dots);
    expect(felt, [selectionTick]);

    await controller.selectTheme(ThemeMode.dark);
    expect(felt, [selectionTick, selectionTick]);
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
    expect(store.getString(ThemeService.storageKey), 'dark');

    controller.clearSaved();
    expect(controller.pageState, AppearancePageState.theme);
  });

  test('the stored choices survive a restart', () async {
    final controller = newController();
    await controller.selectStyle(NumberStyle.dots);
    await controller.selectTheme(ThemeMode.light);

    final reopened = await SettingsStore.open();
    final restartedStyle = NumberStyleStorage(reopened);
    final restartedTheme = ThemeService(reopened);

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

  test('a choice that cannot be stored says so and Retry stores it', () async {
    final platform = RecordingSettingsPlatform();
    final failing = await openRecordingSettings(platform);
    final controller = AppearanceController(
      numberStyle: NumberStyleStorage(failing),
      theme: ThemeService(failing),
    );
    platform.failWrites = true;

    await controller.selectTheme(ThemeMode.dark);

    expect(controller.saveFailed.value, isTrue);
    expect(controller.saved.value, isFalse);

    platform.failWrites = false;
    await controller.retry();

    expect(controller.saveFailed.value, isFalse);
    expect(controller.saved.value, isTrue);
  });
}
