import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The daily backup job at `POST /api/exports` and
/// `GET /api/exports/{jobId}`, also used by the Data page and the Data export
/// screen.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `export-job` fixture. Every other failure is
/// rethrown unchanged.
class ExportService extends ApiService {
  ExportService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/exports';
  static const String fixture = 'export-job';

  /// The body that starts the daily backup: every CSV table into one zip.
  static const Map<String, dynamic> dailyBody = {'tables': 'all'};

  static String statusPath(String jobId) => '$path/$jobId';

  /// Starts the daily backup and returns the job the server created.
  Future<ExportJob> startDaily() async {
    final data = await postJsonObjectOrFixture(
      path,
      body: dailyBody,
      fixture: fixture,
    );
    return parseModel(path, () => ExportJob.fromJson(data));
  }

  /// The job's state, progress, ready zip and 30-day copy history.
  Future<ExportJob> status(String jobId) async {
    final path = statusPath(jobId);
    final data = await getJsonObjectOrFixture(path, fixture: fixture);
    return parseModel(path, () => ExportJob.fromJson(data));
  }
}
