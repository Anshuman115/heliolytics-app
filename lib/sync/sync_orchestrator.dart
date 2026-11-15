import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/api/config/api_config_storage.dart';
import 'package:heliolytics/api/error_messages.dart';
import 'package:heliolytics/health/data/health_data_refresh_coordinator.dart';
import 'package:heliolytics/health/data/metrics_api_client.dart';
import 'package:heliolytics/health/data/sync_coverage.dart';
import 'package:heliolytics/strap/auth/auth_key_status_provider.dart';
import 'package:heliolytics/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/strap/health_config/health_config_service.dart';
import 'package:heliolytics/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/strap/health_config/strap_health_config_provider.dart';
import 'package:heliolytics/strap/link/band_link.dart';
import 'package:heliolytics/strap/fetch/band_link_port.dart';
import 'package:heliolytics/strap/link/band_session_provider.dart';
import 'package:heliolytics/strap/link/band_session_state.dart';
import 'package:heliolytics/sync/cloud_sync_provider.dart';
import 'package:heliolytics/sync/sync_committer.dart';
import 'package:heliolytics/sync/sync_fetcher.dart';
import 'package:heliolytics/sync/sync_log.dart';
import 'package:heliolytics/sync/sync_payload.dart';
import 'package:heliolytics/sync/sync_window.dart';
import 'package:heliolytics/sync/sync_window_plan.dart';

/// Shown when strap sync is blocked until Cloud API is configured.
const String cloudApiRequiredBeforeSyncMessage =
    'Configure Cloud API in Settings before syncing.';

/// Avoid reconnecting and re-uploading on every cold app launch. Manual sync
/// is never throttled and backend coverage remains the fetch authority.
const Duration autoSyncCooldown = Duration(minutes: 15);

/// Runs strap syncs. Manual sync, auto-sync and first-time setup all go through
/// [_sync]; the band lease is the only guard against concurrent strap use.
///
/// The state is the message of the latest failed run, or null. Whether a sync
/// is running is `bandSessionProvider`'s `activeOp`.
class SyncOrchestrator extends Notifier<String?> {
  SyncPayload? _lastPayload;

  AuthKeyStorage get _auth => ref.read(authKeyStorageProvider);

  BandSessionNotifier get _band => ref.read(bandSessionProvider.notifier);

  @override
  String? build() => null;

  Future<void> saveAuthKey(String key) async {
    await _auth.save(key);
    ref.invalidate(authKeyStatusProvider);
    syncLog('Auth key saved');
    state = null;
  }

  Future<void> saveMac(String mac) async {
    await _auth.markSetupPending();
    await _auth.saveMac(mac);
    syncLog('Strap MAC saved');
  }

  Future<bool> hasSavedMac() => _auth.hasMac();

  Future<void> connect() => _sync();

  /// Setup step: connects to the freshly paired strap and reads its health
  /// settings, so a bad pairing fails before the user picks a backfill range.
  /// Returns false after recording the failure in [state].
  Future<bool> connectForSetup() {
    syncLog('Connecting for initial setup');
    return _guarded(
      () => _band.withLink(BandSessionOp.strapConfig, (link) async {
        await _reconcileHealthConfig(link);
        return true;
      }),
      disconnectedMessage: 'Strap disconnected during setup.',
    );
  }

  /// Final setup step: the first sync, over the range the user picked.
  /// Setup stays pending until that sync has been uploaded.
  Future<void> startSetupSync(int backfillDays) async {
    await _auth.markSetupPending();
    if (await _sync(backfillDays: backfillDays)) await _auth.completeSetup();
  }

  /// Syncs on app start when a strap is paired and nothing synced recently.
  /// Skips silently, never as an error, whenever another operation holds the
  /// strap or the Cloud API is not configured.
  Future<void> scheduleAutoConnect() async {
    if (!await _auth.hasKey() ||
        !await _auth.hasMac() ||
        await _auth.isSetupPending()) {
      return;
    }
    if (_strapBusy) return;
    if (!await ref.read(apiConfiguredProvider.future)) {
      syncLog('Auto-sync skipped: configure Cloud API in Settings first');
      return;
    }
    if (await _fetchedRecently()) {
      syncLog(
        'Auto-sync skipped: last fetch is within '
        '${autoSyncCooldown.inMinutes} minutes',
      );
      return;
    }
    // Let flutter_blue_plus finish post-hot-restart cleanup before connecting.
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (await _auth.isSetupPending() || _strapBusy) return;
    syncLog('Auto-sync: connecting to saved strap');
    await _sync();
  }

  /// Uploads the last fetched session again after a failed upload.
  Future<UploadOutcome> retryLastUpload() async {
    final payload = _lastPayload;
    if (payload == null) {
      return UploadFailed(StateError('No session in memory — sync first'));
    }
    return _upload(payload);
  }

  bool get _strapBusy =>
      ref.read(bandSessionProvider).activeOp != BandSessionOp.none;

  /// Connect, reconcile strap health config, fetch, save, upload, release.
  /// Returns true when the session was uploaded.
  Future<bool> _sync({int? backfillDays}) async {
    if (!await ref.read(apiConfiguredProvider.future)) {
      return _fail(cloudApiRequiredBeforeSyncMessage);
    }
    return _guarded(
      () => _band.withLink(
        BandSessionOp.sync,
        (link) => _syncOver(link, backfillDays),
      ),
      disconnectedMessage:
          'Strap disconnected during sync. Reconnect and retry.',
    );
  }

  Future<bool> _syncOver(BandLink link, int? backfillDays) async {
    final strapConfig = await _reconcileHealthConfig(link);
    final plan = await _planWindow(backfillDays);
    final payload = await fetchSession(
      client: link,
      deviceMac: await _auth.readMac(),
      plan: plan,
      strapConfig: strapConfig,
    );
    final battery = payload.session.batteryPercent;
    if (battery != null) await _auth.saveBattery(battery);
    await _auth.saveLastFetchAt(DateTime.now());
    _lastPayload = payload;
    syncLog('✓ fetch done — strap stays connected');
    return await _upload(payload) is Uploaded;
  }

  /// Runs a strap operation and turns every way it can fail into [state].
  Future<bool> _guarded(
    Future<bool> Function() body, {
    required String disconnectedMessage,
  }) async {
    state = null;
    try {
      return await body();
    } on BandUnavailable catch (e) {
      return _fail(e.message);
    } on HealthConfigError catch (e) {
      return _fail(e.message);
    } on BandLinkDisconnectedException {
      return _fail(disconnectedMessage);
    } catch (e) {
      syncLog('✗ unexpected failure', error: e);
      return _fail('Sync failed: ${friendlyError(e).message}');
    }
  }

  /// Reads the strap's health settings, applying the user's saved choices. A
  /// mismatch on a live link is logged and the run continues with the values
  /// the strap actually reports; a lost link throws [HealthConfigError].
  Future<HealthConfigSnapshot?> _reconcileHealthConfig(BandLink link) async {
    try {
      final config = await ref
          .read(strapHealthConfigProvider.notifier)
          .reconcileWithinSession(link);
      syncLog('✓ health configuration read');
      return config;
    } on HealthConfigError catch (error) {
      if (error.requiresReconnect || !link.isCommsReady) rethrow;
      syncLog('• health configuration mismatch: ${error.message}');
      return error.actual;
    }
  }

  Future<SyncWindowPlan> _planWindow(int? backfillDays) async {
    SyncCoverage? coverage;
    try {
      coverage = await ref.read(metricsApiClientProvider).fetchCoverage();
    } catch (e) {
      syncLog(
        'coverage fetch failed, using $initialSyncBackfillDays-day backfill',
        error: e,
      );
    }
    final plan = SyncWindow.plan(
      coverage: coverage,
      userBackfillDays: backfillDays,
    );
    plan.logLines.forEach(syncLog);
    final through = plan.backendDataThrough;
    if (through != null) {
      final gap = DateTime.now().difference(through);
      syncLog('Gap to fill: ${gap.inHours}h ${gap.inMinutes.remainder(60)}m');
    }
    return plan;
  }

  Future<UploadOutcome> _upload(SyncPayload payload) async {
    final outcome = await SyncCommitter(
      repository: ref.read(cloudSyncRepositoryProvider),
      onUploaded: ref.read(healthDataRefreshCoordinatorProvider).afterSync,
    ).commit(payload);
    switch (outcome) {
      case Uploaded(:final result):
        if (!result.complete) {
          syncLog('• partial upload: ${result.partialCodes.join(', ')}');
        }
        state = null;
      case final UploadFailed failed:
        _fail(failed.message);
    }
    return outcome;
  }

  /// The cooldown counts the last completed fetch, not the last confirmed
  /// upload.
  Future<bool> _fetchedRecently() async {
    final last = await _auth.readLastFetchAt();
    return last != null && DateTime.now().difference(last) < autoSyncCooldown;
  }

  bool _fail(String message) {
    syncLog('✗ $message');
    state = message;
    return false;
  }
}

final syncOrchestratorProvider = NotifierProvider<SyncOrchestrator, String?>(
  SyncOrchestrator.new,
);
