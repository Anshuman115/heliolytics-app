import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/strap_upload_queue.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The upload queue facts the phone does not hold yet: the nights behind the
/// waiting upload, the last nights, the two upload preferences and the kind of
/// connection.
///
/// They come from the `strap-upload-queue` capability fixture in debug builds
/// and tests, and nowhere else. A write keeps the value in memory for this
/// session only. The preferences change nothing in the sync: real Wi-Fi
/// gating needs its own sync ticket.
class StrapUploadQueueService extends ApiService {
  StrapUploadQueueService(
    super.config, {
    super.dio,
    super.policy,
    super.signer,
  });

  static const String capability = 'strap-upload-queue';

  final Rxn<StrapUploadQueue> _queue = Rxn<StrapUploadQueue>();

  /// The last value read or written; null before the first read.
  Rxn<StrapUploadQueue> get queue => _queue;

  /// Reads the capability fixture; outside debug and tests it throws
  /// [CapabilityUnavailable].
  Future<StrapUploadQueue> fetch() async {
    final data = await capabilityFixture(capability);
    final found = parseModel(capability, () => StrapUploadQueue.fromJson(data));
    _queue.value = found;
    return found;
  }

  /// Keeps the Wi-Fi only choice in memory.
  Future<StrapUploadQueue> setWifiOnly(bool value) async {
    final current = _queue.value ?? await fetch();
    return _store(current.copyWith(wifiOnly: value));
  }

  /// Keeps the upload after sync choice in memory.
  Future<StrapUploadQueue> setUploadAfterSync(bool value) async {
    final current = _queue.value ?? await fetch();
    return _store(current.copyWith(uploadAfterSync: value));
  }

  StrapUploadQueue _store(StrapUploadQueue value) {
    _queue.value = value;
    return value;
  }
}
