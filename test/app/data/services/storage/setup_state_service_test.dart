import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';

import '../../../../support/fake_band_radio.dart';
import '../../../../support/fake_band_scanner.dart';

const _key = '4a9f22b1c0d38e7f5a162c9b44de10f2';

void main() {
  test('saveProfile stores the profile and completes onboarding', () async {
    final store = _MemoryStore();
    final container = ProviderContainer(
      overrides: [authKeyStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    final service = SetupStateService(container);
    container.read(onboardingProvider);
    await Future<void>.delayed(Duration.zero);
    expect(service.onboardingComplete, isFalse);

    await service.saveProfile(const UserProfile(name: 'Anshu', heightCm: 178));

    expect(service.onboardingComplete, isTrue);
    final saved = await service.readProfile();
    expect(saved?.name, 'Anshu');
    expect(saved?.heightCm, 178);
    expect(await UserProfileStorage(store).isOnboardingComplete(), isTrue);
  });

  test('saveAuthKey stores the key and disconnects the strap link', () async {
    final store = _MemoryStore();
    final session = _CountingSession();
    final band = BandSessionService(
      session: session,
      auth: AuthKeyStorage(store: store),
      radio: FakeBandRadio(),
      scanner: FakeBandScanner(),
    );
    final container = ProviderContainer(
      overrides: [
        authKeyStoreProvider.overrideWithValue(store),
        bandSessionServiceProvider.overrideWithValue(band),
      ],
    );
    addTearDown(container.dispose);
    final service = SetupStateService(container);

    await service.saveAuthKey(_key);

    expect(await AuthKeyStorage(store: store).read(), _key);
    expect(await container.read(authKeyStatusProvider.future), isTrue);
    expect(session.disconnects, 1);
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

class _MemoryStore implements AuthKeyStore {
  final _values = <String, String>{};

  @override
  Future<void> delete(String key) async => _values.remove(key);

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;
}
