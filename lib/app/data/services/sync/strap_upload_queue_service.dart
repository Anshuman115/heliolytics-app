import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/strap_upload_queue.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The upload queue facts the phone does not hold yet: the nights behind the
/// waiting upload and the last nights.
///
/// The sync engine holds one frozen upload split by size, with no night on it,
/// so these come from the `strap-upload-queue` capability fixture in debug
/// builds and tests, and nowhere else. The two upload choices and the
/// connection are not here: the phone keeps them (`UploadPreferencesStorage`
/// and `UploadNetworkGate`).
class StrapUploadQueueService extends ApiService {
  StrapUploadQueueService(
    super.config, {
    super.dio,
    super.policy,
    super.signer,
  });

  static const String capability = 'strap-upload-queue';

  final Rxn<StrapUploadQueue> _queue = Rxn<StrapUploadQueue>();

  /// The last value read; null before the first read.
  Rxn<StrapUploadQueue> get queue => _queue;

  /// Reads the capability fixture; outside debug and tests it throws
  /// [CapabilityUnavailable].
  Future<StrapUploadQueue> fetch() async {
    final data = await capabilityFixture(capability);
    final found = parseModel(capability, () => StrapUploadQueue.fromJson(data));
    _queue.value = found;
    return found;
  }
}
