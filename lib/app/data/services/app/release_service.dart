import 'package:heliolytics/app/data/models/app_release.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The newest app release at `GET /api/releases/latest`: its version, notes,
/// and the APK URL, size, sha256 and signing certificate.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `releases-latest` fixture. Every other failure is
/// rethrown unchanged. The download, the checksum and signature checks and
/// the install are phone work (`AppUpdateCapabilitiesService`), not this read.
class ReleaseService extends ApiService {
  ReleaseService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/releases/latest';
  static const String fixture = 'releases-latest';

  /// The newest release, or the fixture while the route answers 404.
  Future<AppRelease> latest() async {
    final data = await getJsonObjectOrFixture(path, fixture: fixture);
    return parseModel(path, () => AppRelease.fromJson(data));
  }
}
