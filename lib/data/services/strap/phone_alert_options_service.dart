import 'dart:convert';

import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/phone_alert_options.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';

/// The phone settings behind Strap › Phone alert options: quiet hours, the
/// calls-too switch, the call buzz and the app buzz.
///
/// The owner's saved choices are kept in [SettingsStore] and laid over
/// [defaults] field by field, so a default fills any field the owner has not
/// chosen.
class PhoneAlertOptionsService extends GetxService {
  PhoneAlertOptionsService(this._store);

  static const String savedKey = 'heliolytics.phone_alert_options';

  /// What alerts do until the owner saves a choice: no quiet hours, the saved
  /// call pattern until answered, and the strap's own app alert buzz.
  static const PhoneAlertOptions defaults = PhoneAlertOptions(
    quietHours: QuietHours(enabled: false, from: '22:00', to: '07:00'),
    callsToo: false,
    callBuzz: CallBuzz(length: 'untilAnswered', pulsed: true),
    appBuzz: AppBuzz(
      preset: 'single',
      presets: {
        'single': [300],
        'double': [300, 600, 300],
        'triple': [300, 600, 300, 600, 300],
        'long': [1200],
      },
      customOnMs: 300,
      customOffMs: 600,
    ),
  );

  final SettingsStore _store;

  void _log(String message, [Object? error]) =>
      AppLogger.instance.log(message, tag: 'phone_alert_options', error: error);

  /// [defaults] with the saved choices laid over them, read now so a save
  /// applies to the next alert.
  PhoneAlertOptions get current => _over(defaults, _saved());

  Future<PhoneAlertOptions> load() async => current;

  /// Stores [next] as the owner's choice and returns it.
  Future<PhoneAlertOptions> save(PhoneAlertOptions next) async {
    final merged = _over(_saved(), next);
    await _store.set(savedKey, jsonEncode(merged.toJson()));
    return merged;
  }

  PhoneAlertOptions _saved() {
    final raw = _store.getString(savedKey);
    if (raw == null || raw.isEmpty) return const PhoneAlertOptions();
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return const PhoneAlertOptions();
      return PhoneAlertOptions.fromJson(json);
    } catch (error) {
      _log('saved options could not be read, using defaults', error);
      return const PhoneAlertOptions();
    }
  }

  /// [next]'s fields laid over [base]; a null field keeps [base]'s.
  PhoneAlertOptions _over(
    PhoneAlertOptions base,
    PhoneAlertOptions next,
  ) => PhoneAlertOptions(
    quietHours: next.quietHours == null
        ? base.quietHours
        : QuietHours(
            enabled: next.quietHours!.enabled ?? base.quietHours?.enabled,
            from: next.quietHours!.from ?? base.quietHours?.from,
            to: next.quietHours!.to ?? base.quietHours?.to,
          ),
    callsToo: next.callsToo ?? base.callsToo,
    callBuzz: next.callBuzz == null
        ? base.callBuzz
        : CallBuzz(
            length: next.callBuzz!.length ?? base.callBuzz?.length,
            pulsed: next.callBuzz!.pulsed ?? base.callBuzz?.pulsed,
          ),
    appBuzz: next.appBuzz == null
        ? base.appBuzz
        : AppBuzz(
            preset: next.appBuzz!.preset ?? base.appBuzz?.preset,
            presets: next.appBuzz!.presets ?? base.appBuzz?.presets,
            customOnMs: next.appBuzz!.customOnMs ?? base.appBuzz?.customOnMs,
            customOffMs: next.appBuzz!.customOffMs ?? base.appBuzz?.customOffMs,
          ),
  );
}
