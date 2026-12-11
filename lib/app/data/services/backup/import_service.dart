import 'dart:typed_data';

import 'package:heliolytics/app/data/models/import_result.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Restoring a backup copy at `POST /api/imports`.
///
/// The request body is the zip itself. The import is idempotent, so sending
/// the same copy twice reports the second copy's records as skipped.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `import-result` fixture. Every other failure is
/// rethrown unchanged.
class ImportService extends ApiService {
  ImportService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/imports';
  static const String fixture = 'import-result';
  static const String zipContentType = 'application/zip';

  /// Uploads [zip] and returns what the restore put back.
  Future<ImportResult> uploadZip(Uint8List zip) async {
    final data = await readOrFixture(
      path,
      fixture: fixture,
      read: () async {
        final request = await buildMultipart(
          path,
          body: zip,
          contentType: zipContentType,
        );
        return decodeJsonObject(
          path,
          await send(request, await requireApiKey()),
        );
      },
    );
    return parseModel(path, () => ImportResult.fromJson(data));
  }
}
