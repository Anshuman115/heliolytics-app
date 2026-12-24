import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/strap/profile/strap_profile_message.dart';
import 'package:heliolytics/data/services/strap/profile/strap_profile_service.dart';

import '../../../../support/memory_settings.dart';
import '../../../../support/scripted_strap.dart';

class _MockProfile extends Mock implements ProfileService {}

UserProfileDetails _details({double? weightKg = 72.5, String? name}) =>
    UserProfileDetails(
      name: name,
      birthDate: DateTime.utc(1999, 3, 14),
      sex: 'male',
      heightCm: 178,
      weightKg: weightKg,
    );

void main() {
  late _MockProfile profile;
  late StreamController<void> changes;
  late ScriptedLink link;
  late ScriptedBand band;
  late StrapProfileService service;

  setUp(() {
    profile = _MockProfile();
    changes = StreamController<void>.broadcast();
    when(() => profile.changes).thenAnswer((_) => changes.stream);
    when(profile.fetchProfile).thenAnswer((_) async => _details());
    link = ScriptedLink(
      (_) => [
        [0x02, 0x01],
      ],
    );
    band = ScriptedBand(link);
    service = StrapProfileService(
      band: band,
      profile: profile,
      store: testSettings,
    );
  });

  tearDown(() {
    service.onClose();
    changes.close();
  });

  const fixed =
      '01 4f 07 00 00 cf 07 03 0e 00 b2 00 a4 38 01 00 00 00 00 00 00 00';

  test('the message holds the profile, weight in 200ths of a kilogram', () {
    expect(
      hex(encodeStrapProfile(_details(name: ' Asha é '))!),
      '$fixed 75 6e 6b 6e 6f 77 6e 00 09 41 73 68 61 20 c3 a9 00',
    );
    expect(encodeStrapProfile(_details(weightKg: null)), isNull);
  });

  test('a missing or blank name is sent as Heliolytics', () {
    for (final name in [null, '', '   ']) {
      expect(
        hex(encodeStrapProfile(_details(name: name))!),
        '$fixed 75 6e 6b 6e 6f 77 6e 00 09 '
        '48 65 6c 69 6f 6c 79 74 69 63 73 00',
        reason: 'name: "$name"',
      );
    }
  });

  test(
    'an accepted profile is sent once until it or the strap changes',
    () async {
      await pumpEventQueue();
      expect(link.sent, hasLength(1));

      band
        ..drop()
        ..comeBack();
      await pumpEventQueue();
      expect(link.sent, hasLength(1));

      when(
        profile.fetchProfile,
      ).thenAnswer((_) async => _details(weightKg: 73));
      changes.add(null);
      await pumpEventQueue();
      expect(link.sent, hasLength(2));

      band
        ..drop()
        ..mac = 'BB'
        ..comeBack();
      await pumpEventQueue();
      expect(link.sent, hasLength(3));
    },
  );

  test('a refused profile is sent again at the next connect', () async {
    link.reply = (_) => [
      [0x02, 0x00],
    ];
    await pumpEventQueue();
    band
      ..drop()
      ..comeBack();
    await pumpEventQueue();
    expect(link.sent, hasLength(2));
  });
}
