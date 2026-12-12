import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/data/services/api/api_path.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The daily backup job at `POST /api/exports` and
/// `GET /api/exports/{jobId}`, also used by the Data page and the Data export
/// screen.
///
/// The read route is not registered on the server yet, so a 404 without an
/// error object returns the bundled `export-job` fixture. Writes never fall
/// back to a fixture. Every other failure is rethrown unchanged.
class ExportService extends ApiService {
  ExportService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/exports';
  static const String fixture = 'export-job';
  static const String cancelledFixture = 'export-job-cancelled';

  /// The body that starts the daily backup: every CSV table into one zip.
  static const Map<String, dynamic> dailyBody = {'tables': 'all'};

  static String statusPath(String jobId) =>
      '$path/${ApiPath.segment(jobId)}';

  static String cancelPath(String jobId) =>
      '$path/${ApiPath.segment(jobId)}/cancel';

  /// Starts the daily backup and returns the job the server created.
  Future<ExportJob> startDaily() async {
    final data = await postJsonObjectOrFixture(
      path,
      body: dailyBody,
      fixture: fixture,
    );
    return parseModel(path, () => ExportJob.fromJson(data));
  }

  /// Starts a range export: the CSV [tables] for the days from [from] to
  /// [to], each given as a `YYYY-MM-DD` day key. Poll and cancel through
  /// [status] and [cancel] like any other job.
  Future<ExportJob> startRange({
    required String from,
    required String to,
    required List<String> tables,
  }) async {
    final data = await postJsonObjectOrFixture(
      path,
      body: {'from': from, 'to': to, 'tables': tables},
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

  /// Stops a running job. The server returns the job with state failed and
  /// error cancelled; a job that already finished comes back unchanged.
  Future<ExportJob> cancel(String jobId) async {
    final path = cancelPath(jobId);
    final data = await postJsonObjectOrFixture(path, fixture: cancelledFixture);
    return parseModel(path, () => ExportJob.fromJson(data));
  }
}
