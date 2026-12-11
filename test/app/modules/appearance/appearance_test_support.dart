import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/number_style.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/app/data/services/storage/theme_service.dart';
import 'package:heliolytics/app/modules/appearance/controllers/appearance_controller.dart';

class _MemoryStore implements AuthKeyStore {
  final values = <String, String>{};

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// Registers the Appearance controller over phone storages with a given
/// starting choice, as the phone would hold it.
class AppearanceFixture {
  AppearanceFixture._({
    required this.numberStyle,
    required this.theme,
    required this.section,
    required this.saved,
  });

  final NumberStyleStorage numberStyle;
  final ThemeService theme;
  final AppearanceSection section;
  final bool saved;

  static AppearanceFixture _base({
    NumberStyle style = NumberStyle.plain,
    ThemeMode mode = ThemeMode.system,
    AppearanceSection section = AppearanceSection.numbers,
    bool saved = false,
  }) {
    final numberStyle = NumberStyleStorage(_MemoryStore());
    numberStyle.style.value = style;
    final theme = ThemeService(_MemoryStore());
    theme.mode.value = mode;
    return AppearanceFixture._(
      numberStyle: numberStyle,
      theme: theme,
      section: section,
      saved: saved,
    );
  }

  factory AppearanceFixture.numbers() => _base();

  factory AppearanceFixture.themeDark() =>
      _base(mode: ThemeMode.dark, section: AppearanceSection.theme);

  factory AppearanceFixture.saved() =>
      _base(style: NumberStyle.dots, saved: true);

  AppearanceController put() {
    Get.put<NumberStyleStorage>(numberStyle, permanent: true);
    Get.put<ThemeService>(theme, permanent: true);
    final controller = Get.put<AppearanceController>(
      AppearanceController(numberStyle: numberStyle, theme: theme),
    );
    controller.section.value = section;
    controller.saved.value = saved;
    return controller;
  }
}
