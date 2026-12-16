import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/display_prefs.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/profile/display_prefs_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

import '../../../../support/memory_settings.dart';

class _MockProfile extends Mock implements ProfileService {}

void main() {
  late _MockProfile profile;
  late RxBool phoneCopy;

  setUp(() {
    profile = _MockProfile();
    phoneCopy = false.obs;
    when(() => profile.showingPhoneCopy).thenReturn(phoneCopy);
  });

  test('without a saved choice the defaults are 24 h, metric and Monday', () {
    final service = DisplayPrefsService(testSettings);

    expect(service.hour24.value, isTrue);
    expect(service.units.value, UnitSystem.metric);
    expect(service.imperial, isFalse);
    expect(service.weekStart.value, WeekStart.monday);
  });

  test('a cold start reads the copy kept on the phone', () async {
    final settings = await openMemorySettings({
      DisplayPrefsService.unitsKey: 'imperial',
      DisplayPrefsService.timeFormatKey: '12h',
      DisplayPrefsService.weekStartKey: 'saturday',
    });

    final service = DisplayPrefsService(settings);

    expect(service.hour24.value, isFalse);
    expect(service.imperial, isTrue);
    expect(service.weekStart.value, WeekStart.saturday);
  });

  test('the start-up read applies the profile and keeps a phone copy', () async {
    when(() => profile.fetchProfile()).thenAnswer(
      (_) async => const UserProfileDetails(
        units: 'imperial',
        timeFormat: '12h',
        weekStart: 'sunday',
      ),
    );
    final service = DisplayPrefsService(testSettings, profile: profile);

    await service.refresh();

    expect(service.imperial, isTrue);
    expect(service.hour24.value, isFalse);
    expect(service.weekStart.value, WeekStart.sunday);
    final restarted = DisplayPrefsService(await SettingsStore.open());
    expect(restarted.imperial, isTrue);
    expect(restarted.hour24.value, isFalse);
    expect(restarted.weekStart.value, WeekStart.sunday);
  });

  test('an offline start-up keeps the choices stored on the phone', () async {
    final settings = await openMemorySettings({
      DisplayPrefsService.timeFormatKey: '12h',
      DisplayPrefsService.weekStartKey: 'sunday',
    });
    when(() => profile.fetchProfile()).thenThrow(
      DioException.connectionError(
        requestOptions: RequestOptions(path: ProfileService.profilePath),
        reason: 'offline',
      ),
    );
    final service = DisplayPrefsService(settings, profile: profile);

    await service.refresh();

    expect(service.hour24.value, isFalse);
    expect(service.weekStart.value, WeekStart.sunday);
  });

  test('the phone profile holds no choices and never replaces them', () async {
    final settings = await openMemorySettings({
      DisplayPrefsService.unitsKey: 'imperial',
    });
    phoneCopy.value = true;
    when(
      () => profile.fetchProfile(),
    ).thenAnswer((_) async => const UserProfileDetails());
    final service = DisplayPrefsService(settings, profile: profile);

    await service.refresh();

    expect(service.imperial, isTrue);
  });

  test('a served profile with no choice falls back to the defaults', () async {
    final settings = await openMemorySettings({
      DisplayPrefsService.timeFormatKey: '12h',
    });
    when(
      () => profile.fetchProfile(),
    ).thenAnswer((_) async => const UserProfileDetails());
    final service = DisplayPrefsService(settings, profile: profile);

    await service.refresh();

    expect(service.hour24.value, isTrue);
  });

  test('apply after a Preferences save updates the values and the copy', () async {
    final service = DisplayPrefsService(testSettings);

    await service.apply(
      units: 'imperial',
      timeFormat: '12h',
      weekStart: 'saturday',
    );

    expect(service.imperial, isTrue);
    expect(service.hour24.value, isFalse);
    expect(service.weekStart.value, WeekStart.saturday);
    final restarted = DisplayPrefsService(await SettingsStore.open());
    expect(restarted.weekStart.value, WeekStart.saturday);

    await service.apply(units: 'metric', timeFormat: '24h', weekStart: 'monday');

    expect(service.imperial, isFalse);
    expect(service.hour24.value, isTrue);
    expect(service.weekStart.value, WeekStart.monday);
  });

  test('a slow start-up read does not undo a choice made meanwhile', () async {
    final pending = Completer<UserProfileDetails>();
    when(() => profile.fetchProfile()).thenAnswer((_) => pending.future);
    final service = DisplayPrefsService(testSettings, profile: profile);

    final refresh = service.refresh();
    await service.apply(
      units: 'imperial',
      timeFormat: '12h',
      weekStart: 'sunday',
    );
    pending.complete(
      const UserProfileDetails(
        units: 'metric',
        timeFormat: '24h',
        weekStart: 'monday',
      ),
    );
    await refresh;

    expect(service.imperial, isTrue);
    expect(service.hour24.value, isFalse);
    expect(service.weekStart.value, WeekStart.sunday);
  });
}
