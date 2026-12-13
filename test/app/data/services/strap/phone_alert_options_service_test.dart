import 'dart:io';
import 'dart:convert';


import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/phone_alert_options.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/strap/phone_alert_options_service.dart';

import '../../../../support/memory_store.dart';

class _MemoryBundle extends CachingAssetBundle {
  _MemoryBundle(this.values);

  final Map<String, String> values;

  @override
  Future<ByteData> load(String key) async {
    final value = values[key];
    if (value == null) {
      throw FlutterError('Unable to load asset: $key');
    }
    return ByteData.sublistView(utf8.encode(value));
  }
}

const _fixture = 'assets/fixtures/capabilities/strap-phone-alert-options.json';

ApiService _api() => ApiService(ApiConfigStorage(MemoryStore()))
  ..fixtures = FixtureStore(bundle: _MemoryBundle({_fixture: _readFixture()}));

String _readFixture() {
  final file = File(_fixture).readAsStringSync();
  return file;
}

void main() {
  test('reads the capability defaults', () async {
    final service = PhoneAlertOptionsService(_api(), MemoryStore());

    final options = await service.load();

    expect(options.quietHours?.enabled, isTrue);
    expect(options.quietHours?.from, '22:30');
    expect(options.quietHours?.to, '07:00');
    expect(options.callsToo, isFalse);
    expect(options.callBuzz?.length, '10s');
    expect(options.appBuzz?.preset, 'double');
    expect(options.appBuzz?.presets?['triple'], [300, 600, 300, 600, 300]);
  });

  test('a saved choice is laid over the defaults', () async {
    final store = MemoryStore();
    final service = PhoneAlertOptionsService(_api(), store);

    await service.save(
      const PhoneAlertOptions(
        quietHours: QuietHours(from: '23:00'),
        callBuzz: CallBuzz(length: '15s'),
      ),
    );
    final options = await service.load();

    expect(options.quietHours?.from, '23:00');
    expect(options.quietHours?.to, '07:00');
    expect(options.quietHours?.enabled, isTrue);
    expect(options.callBuzz?.length, '15s');
    expect(options.appBuzz?.preset, 'double');
  });

  test('unreadable saved json falls back to the defaults', () async {
    final store = MemoryStore()..data['heliolytics.phone_alert_options'] = '{';
    final service = PhoneAlertOptionsService(_api(), store);

    final options = await service.load();

    expect(options.quietHours?.from, '22:30');
  });
}
