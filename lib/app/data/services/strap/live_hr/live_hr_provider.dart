import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';

/// The only construction site of [LiveHrService].
final liveHrServiceProvider = Provider<LiveHrService>((ref) {
  final service = LiveHrService(band: ref.read(bandSessionServiceProvider));
  ref.onDispose(service.onClose);
  return service;
});
