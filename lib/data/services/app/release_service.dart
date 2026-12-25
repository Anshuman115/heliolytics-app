import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:ota_update/ota_update.dart';

import 'package:heliolytics/core/build_config.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/app_release.dart';
import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/data/services/storage/update_check_storage.dart';

/// Why a release check gave no answer.
enum ReleaseCheckFailure { offline, rateLimited, unreadable }

/// The newest app release, read from GitHub.
///
/// It has its own HTTP client, so the server token and user data never go to
/// GitHub.
class ReleaseService extends GetxService {
  ReleaseService({
    required UpdateCheckStorage storage,
    required AppVersionService version,
    String baseUrl = releaseApiBase,
    Future<String?> Function()? abi,
    DateTime Function()? now,
    bool enabled = true,
  }) : _storage = storage,
       _version = version,
       _abi = abi ?? OtaUpdate().getAbi,
       _now = now ?? DateTime.now,
       _enabled = enabled,
       _dio = Dio(
         BaseOptions(
           baseUrl: baseUrl,
           connectTimeout: const Duration(seconds: 10),
           receiveTimeout: const Duration(seconds: 15),
           headers: {'Accept': 'application/vnd.github+json'},
         ),
       );

  static const String latestPath =
      '/repos/Anshuman115/heliolytics-app/releases/latest';
  static const String releasesPage =
      'https://github.com/Anshuman115/heliolytics-app/releases';
  static const Duration autoCheckEvery = Duration(hours: 24);

  final UpdateCheckStorage _storage;
  final AppVersionService _version;
  final Future<String?> Function() _abi;
  final DateTime Function() _now;
  final bool _enabled;
  final Dio _dio;

  Future<ReleaseCheckFailure?>? _inFlight;

  /// The newest release seen, kept across restarts.
  AppRelease? get release => _storage.release.value;

  DateTime? get lastCheckedAt => _storage.lastCheckedAt.value;

  String get installedVersion => _version.version.value;

  /// The newer version to offer, or null.
  String? get availableVersion {
    final latest = release;
    final installed = installedVersion;
    if (latest == null || !latest.isNewerThan(installed)) return null;
    return latest.version;
  }

  /// Asks GitHub now; null on success. Calls while one runs share it.
  Future<ReleaseCheckFailure?> check() =>
      _inFlight ??= _check().whenComplete(() => _inFlight = null);

  /// The automatic check: once a day, and silent. A try that got no reply
  /// does not count.
  Future<void> checkIfDue() async {
    final tried = _storage.lastTriedAt;
    if (tried != null && _now().difference(tried).abs() < autoCheckEvery) {
      return;
    }
    await check();
  }

  Future<ReleaseCheckFailure?> _check() async {
    if (!_enabled) return null;
    try {
      final reply = await _dio.get<String>(
        latestPath,
        options: Options(responseType: ResponseType.plain),
      );
      final latest = AppRelease.fromGitHub(
        jsonDecode(reply.data!) as Map<String, dynamic>,
        abi: await _abi(),
      );
      await _storage.recordRelease(latest, at: _now());
      return null;
    } catch (error) {
      AppLogger.instance.log(
        'Update check failed',
        tag: 'updates',
        error: error,
      );
      final failure = _failureFor(error);
      if (failure != ReleaseCheckFailure.offline) {
        await _storage.recordTry(_now());
      }
      return failure;
    }
  }

  static ReleaseCheckFailure _failureFor(Object error) {
    if (error is! DioException) return ReleaseCheckFailure.unreadable;
    final status = error.response?.statusCode;
    if (status == 403 || status == 429) return ReleaseCheckFailure.rateLimited;
    if (status != null) {
      return ReleaseCheckFailure.unreadable;
    }
    return ReleaseCheckFailure.offline;
  }
}
