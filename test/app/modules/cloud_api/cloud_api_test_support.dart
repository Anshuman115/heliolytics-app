import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/health/health_data_refresh_coordinator.dart';

const String cloudApiStoredUrl = 'https://api.heliolytics.app';
const String cloudApiStoredKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

class MockApiConfigStorage extends Mock implements ApiConfigStorage {}

class MockApiService extends Mock implements ApiService {}

class MockHealthDataRefreshCoordinator extends Mock
    implements HealthDataRefreshCoordinator {}
