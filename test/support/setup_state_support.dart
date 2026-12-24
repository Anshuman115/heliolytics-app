import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';

import 'memory_settings.dart';
import 'strap_state_cleaner_support.dart';
import 'memory_store.dart';
import 'test_server.dart';

/// The strap link behind a [setupStateFor] gate.
class MockSetupBand extends Mock implements BandSessionService {}

/// A mocked [SetupStateService] that Get can register.
class MockSetupStateService extends Mock implements SetupStateService {
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});
  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

/// A setup gate for tests: onboarded and keyed unless said otherwise. It
/// reads and writes in-memory storage, and [band] is a mock unless given.
SetupStateService setupStateFor({
  bool onboardingDone = true,
  bool hasKey = true,
  void Function(String route)? goTo,
  String? coldStartResume,
  UserProfileStorage? profiles,
  AuthKeyStorage? auth,
  BandSessionService? band,
  ServerConnection? server,
}) => SetupStateService(
  server: server ?? testServer(),
  profiles: profiles ?? UserProfileStorage(testSettings),
  auth: auth ?? AuthKeyStorage(store: MemoryStore(), settings: testSettings),
  band: band ?? MockSetupBand(),
  strapState: cleanerFor(
    auth ?? AuthKeyStorage(store: MemoryStore(), settings: testSettings),
    testSettings,
  ),
  onboardingDone: onboardingDone,
  hasKey: hasKey,
  goTo: goTo,
  coldStartResume: coldStartResume,
);
