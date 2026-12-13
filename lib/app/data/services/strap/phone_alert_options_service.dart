import 'dart:convert';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/phone_alert_options.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

/// The phone settings behind Strap › Phone alert options.
///
/// Quiet hours, the calls-too switch, the call buzz and the app buzz have no
/// settings source yet, so the `strap-phone-alert-options` capability supplies
/// their defaults. The owner's saved choices are kept in [AuthKeyStore] and
/// laid over those defaults, field by field, so a capability value fills any
/// field the owner has not chosen.
class PhoneAlertOptionsService extends GetxService {
  PhoneAlertOptionsService(this._api, this._store);

  static const String capability = 'strap-phone-alert-options';
  static const String _savedKey = 'heliolytics.phone_alert_options';

  final ApiService _api;
  final AuthKeyStore _store;

  /// The last options read or saved, defaults with saved choices applied.
  final Rx<PhoneAlertOptions?> options = Rx<PhoneAlertOptions?>(null);

  void _log(String message, [Object? error]) =>
      AppLogger.instance.log(message, tag: 'phone_alert_options', error: error);

  /// The capability defaults with saved choices laid over them.
  Future<PhoneAlertOptions> load() async {
    final defaults = await _defaults();
    final saved = await _saved();
    final merged = _over(defaults, saved);
    options.value = merged;
    return merged;
  }

  /// Stores [next] as the owner's choice and returns it.
  Future<PhoneAlertOptions> save(PhoneAlertOptions next) async {
    final current = await _saved();
    final merged = _over(current, next);
    await _store.write(_savedKey, jsonEncode(merged.toJson()));
    options.value = _over(options.value ?? next, next);
    return merged;
  }

  Future<PhoneAlertOptions> _defaults() async {
    final data = await _api.capabilityFixture(capability);
    return _api.parseModel(capability, () => PhoneAlertOptions.fromJson(data));
  }

  Future<PhoneAlertOptions> _saved() async {
    final raw = await _store.read(_savedKey);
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
