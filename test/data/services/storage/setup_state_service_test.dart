import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session.dart';

import '../../../support/fake_band_radio.dart';
import '../../../support/fake_band_scanner.dart';
import '../../../support/memory_store.dart';
import '../../../support/memory_settings.dart';
import '../../../support/strap_state_cleaner_support.dart';
import '../../../support/test_server.dart';

const _key = '4a9f22b1c0d38e7f5a162c9b44de10f2';

void main() {
  late MemoryStore store;
  late _CountingSession session;
  late SetupStateService service;

  setUp(() {
    store = MemoryStore();
    session = _CountingSession();
    service = SetupStateService(
      server: testServer(),
      profiles: UserProfileStorage(testSettings),
      auth: AuthKeyStorage(store: store, settings: testSettings),
      band: BandSessionService(
        session: session,
        auth: AuthKeyStorage(store: store, settings: testSettings),
        radio: FakeBandRadio(),
        scanner: FakeBandScanner(),
      ),
      strapState: cleanerFor(
        AuthKeyStorage(store: store, settings: testSettings),
        testSettings,
      ),
      onboardingDone: false,
      hasKey: false,
    );
  });

  test('saveProfile stores the profile and completes onboarding', () async {
    expect(service.onboardingDone.value, isFalse);

    await service.saveProfile(const UserProfile(name: 'Anshu', heightCm: 178));

    expect(service.onboardingDone.value, isTrue);
    final saved = await service.readProfile();
    expect(saved?.name, 'Anshu');
    expect(saved?.heightCm, 178);
    expect(
      await UserProfileStorage(testSettings).isOnboardingComplete(),
      isTrue,
    );
  });

  test('a Back press left over from setup does not reopen it', () {
    final visited = <String>[];
    final done = SetupStateService(
      server: testServer(),
      profiles: UserProfileStorage(testSettings),
      auth: AuthKeyStorage(store: store, settings: testSettings),
      band: BandSessionService(
        session: session,
        auth: AuthKeyStorage(store: store, settings: testSettings),
        radio: FakeBandRadio(),
        scanner: FakeBandScanner(),
      ),
      strapState: cleanerFor(
        AuthKeyStorage(store: store, settings: testSettings),
        testSettings,
      ),
      onboardingDone: true,
      hasKey: true,
      goTo: visited.add,
    )..backTo = '/setup/scan';

    done.serverConnected();

    expect(visited, ['/']);
  });

  test('saveAuthKey stores the key and disconnects the strap link', () async {
    await service.saveAuthKey(_key);

    expect(
      await AuthKeyStorage(store: store, settings: testSettings).read(),
      _key,
    );
    expect(service.hasKey.value, isTrue);
    expect(session.disconnects, 1);
  });

  test('forgetStrap removes the key and disconnects the strap link', () async {
    await service.saveAuthKey(_key);
    session.disconnects = 0;

    await service.forgetStrap();

    expect(
      await AuthKeyStorage(store: store, settings: testSettings).read(),
      isNull,
    );
    expect(service.hasKey.value, isFalse);
    expect(session.disconnects, greaterThan(0));
  });
}

class _CountingSession extends BandSession {
  int disconnects = 0;

  @override
  Future<void> disconnect() async {
    disconnects++;
    await super.disconnect();
  }
}
