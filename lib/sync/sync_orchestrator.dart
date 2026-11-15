import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/api/config/api_config_storage.dart';
import 'package:heliolytics/api/error_messages.dart';
import 'package:heliolytics/health/data/health_data_refresh_coordinator.dart';
import 'package:heliolytics/health/data/metrics_api_client.dart';
import 'package:heliolytics/strap/auth/auth_key_status_provider.dart';
import 'package:heliolytics/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/strap/health_config/health_config_service.dart';
import 'package:heliolytics/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/strap/health_config/strap_health_config_provider.dart';
import 'package:heliolytics/strap/link/band_link.dart';
import 'package:heliolytics/strap/link/band_link_port.dart';
import 'package:heliolytics/strap/link/band_session_provider.dart';
import 'package:heliolytics/strap/link/band_session_state.dart';
import 'package:heliolytics/sync/cloud_sync_provider.dart';
import 'package:heliolytics/sync/session_state.dart';
import 'package:heliolytics/sync/session_store.dart';
import 'package:heliolytics/sync/sync_committer.dart';
import 'package:heliolytics/sync/sync_coverage.dart';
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

/// Owns the strap sync state. Manual sync, auto-sync and first-time setup all
/// run through [_sync]; the band lease supplies every "strap busy" guard.
class SyncOrchestrator extends Notifier<SessionSnapshot> {
  SyncPayload? _lastPayload;

  AuthKeyStorage get _auth => ref.read(authKeyStorageProvider);

  @override
  SessionSnapshot build() {
    unawaited(_loadAuthKeyState());
    return SessionSnapshot.initial;
  }

  Future<void> _loadAuthKeyState() async {
    final hasKey = await _auth.hasKey();
    syncLog('App initialized. Auth key: ${hasKey ? "present" : "missing"}');
    if (!hasKey && state.state == SessionState.idle) {
      state = const SessionSnapshot(SessionState.noAuthKey);
    }
  }

  Future<void> saveAuthKey(String key) async {
    await _auth.save(key);
    ref.invalidate(authKeyStatusProvider);
    syncLog('Auth key saved');
    if (state.state == SessionState.noAuthKey ||
        state.state == SessionState.error) {
      state = const SessionSnapshot(SessionState.idle);
    }
  }

  Future<void> saveMac(String mac) async {
    await _auth.markSetupPending();
    await _auth.saveMac(mac);
    syncLog('Strap MAC saved');
  }

  Future<bool> hasSavedMac() => _auth.hasMac();

  /// Manual sync.
  Future<void> connect() => _sync();

  /// Setup step: connects to the freshly paired strap and reads its health
  /// settings, so a bad pairing fails before the user picks a backfill range.
  Future<void> connectForSetup() async {
    if (!_canStart) return;
    state = const SessionSnapshot(SessionState.connecting);
    syncLog('Connecting for initial setup');
    final ok = await _guarded(() async {
      final lease = await ref
          .read(bandSessionProvider.notifier)
          .open(BandSessionOp.strapConfig);
      try {
        await _reconcileHealthConfig(lease.link);
      } finally {
        lease.release();
      }
      return true;
    }, disconnectedMessage: 'Strap disconnected during setup.');
    if (ok) state = const SessionSnapshot(SessionState.connected);
  }

  /// Final setup step: the first sync, over the range the user picked.
  /// Setup stays pending until that sync has been uploaded.
  Future<void> startSetupSync(int backfillDays) async {
    await _auth.markSetupPending();
    if (await _sync(backfillDays: backfillDays)) await _auth.completeSetup();
  }

  /// Syncs on app start when a strap is paired and nothing synced recently.
  Future<void> scheduleAutoConnect() async {
    if (!await _auth.hasKey() ||
        !await _auth.hasMac() ||
        await _auth.isSetupPending()) {
      return;
    }
    // Another operation owns the strap; auto-sync never reports that as an
    // error.
    if (ref.read(bandSessionProvider).activeOp != BandSessionOp.none) return;
    if (state.state != SessionState.idle) return;
    if (await _syncedRecently()) {
      syncLog('Auto-sync skipped: last sync is within 15 minutes');
      return;
    }
    // Let flutter_blue_plus finish post-hot-restart cleanup before connecting.
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (await _auth.isSetupPending() || state.state != SessionState.idle) {
      return;
    }
    syncLog('Auto-sync: connecting to saved strap');
    await _sync(opportunistic: true);
  }

  /// Uploads the last fetched session again after a failed upload.
  Future<UploadOutcome> retryLastUpload() async {
    final payload = _lastPayload;
    if (payload == null) {
      return UploadFailed(StateError('No session in memory — sync first'));
    }
    return _upload(payload);
  }

  bool get _canStart =>
      state.state == SessionState.idle ||
      state.state == SessionState.error ||
      state.state == SessionState.connected;

  /// Connect, reconcile strap health config, fetch, save, upload, release.
  /// Returns true when the session was uploaded.
  ///
  /// An [opportunistic] run skips quietly when the Cloud API is not configured
  /// instead of reporting an error.
  Future<bool> _sync({int? backfillDays, bool opportunistic = false}) async {
    if (!_canStart) return false;
    if (!await ref.read(apiConfiguredProvider.future)) {
      if (opportunistic) {
        syncLog('Auto-sync skipped: configure Cloud API in Settings first');
        return false;
      }
      return _fail(cloudApiRequiredBeforeSyncMessage);
    }
    if (!_canStart) return false;

    state = const SessionSnapshot(SessionState.connecting);
    return _guarded(() async {
      final lease = await ref
          .read(bandSessionProvider.notifier)
          .open(BandSessionOp.sync);
      try {
        return await _syncOver(lease.link, backfillDays);
      } finally {
        lease.release();
      }
    }, disconnectedMessage: 'Strap disconnected during sync. Reconnect and retry.');
  }

  Future<bool> _syncOver(BandLink link, int? backfillDays) async {
    final strapConfig = await _reconcileHealthConfig(link);
    final plan = await _planWindow(backfillDays);
    state = const SessionSnapshot(SessionState.fetching);
    final payload = await fetchSession(
      client: link,
      deviceMac: await _auth.readMac(),
      plan: plan,
      strapConfig: strapConfig,
    );
    final battery = payload.session.batteryPercent;
    if (battery != null) await _auth.saveBattery(battery);
    final store = await ref.read(sessionStoreProvider.future);
    await store.save(payload.session, payload.catalog);
    _lastPayload = payload;
    syncLog('✓ fetch done — strap stays connected');
    state = const SessionSnapshot(SessionState.connected);
    return await _upload(payload) is Uploaded;
  }

  /// Turns every way a strap operation can fail into the error state.
  Future<bool> _guarded(
    Future<bool> Function() body, {
    required String disconnectedMessage,
  }) async {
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
      return _fail('Sync failed: ${friendlyError(e)}');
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

  /// Uploads [payload] and moves the state to match the outcome.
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
        state = const SessionSnapshot(SessionState.connected);
      case final UploadFailed failed:
        _fail(failed.message);
    }
    return outcome;
  }

  /// The auto-sync cooldown counts the last completed fetch, not the last
  /// confirmed upload.
  Future<bool> _syncedRecently() async {
    final store = await ref.read(sessionStoreProvider.future);
    final last = await store.latest();
    if (last == null) return false;
    final at = last.endedAt ?? last.startedAt;
    return DateTime.now().difference(at) < autoSyncCooldown;
  }

  /// Moves to the error state and returns false.
  bool _fail(String message) {
    syncLog('✗ $message');
    state = SessionSnapshot.error(message);
    return false;
  }
}

final syncOrchestratorProvider =
    NotifierProvider<SyncOrchestrator, SessionSnapshot>(SyncOrchestrator.new);
