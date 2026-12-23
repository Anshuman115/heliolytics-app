import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/strap_label.dart';
import 'package:heliolytics/data/models/strap_firmware.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/firmware/strap_firmware_service.dart';
import 'package:heliolytics/data/services/strap/link/band_scanner.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/link/strap_proximity.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/routes/release_hidden.dart';

/// The Manage strap states OpenPencil draws. The sheet states come first, then the
/// firmware flow, then the page states.
enum ManageStrapState {
  details,
  rename,
  forgetConfirm,
  pairAnother,
  firmwareChecking,
  updateAvailable,
  installing,
  failed,
  done,
  renameSaving,
  renameFailed,
  upToDate,
  chargeFirst,
  offline,
  strapAway,
  renamed,
}

/// One strap found while looking for another to pair.
class PairCandidate {
  const PairCandidate({
    required this.id,
    required this.name,
    required this.rssi,
    required this.near,
  });

  final String id;
  final String name;
  final int rssi;
  final bool near;
}

/// Strap › Manage strap: the paired strap's name, address and firmware, plus
/// the rename, forget, pair-another and firmware-update flows.
///
/// Every drawn value comes from a service the app already has: the name and
/// address from [AuthKeyStorage], the link and battery from
/// [BandSessionService], the `Synced` caption from the last fetch time, the
/// Internet row from [ConnectivityState], the pair-another scan from
/// [BandSessionService], and the firmware from [StrapFirmwareService].
///
/// Rules from `notes/strap-setup-you.md`:
/// - `strap.manage-strap.charge-first`: the update needs `level < 30`
///   ([updateMinLevel]).
/// - The rename counter in OpenPencil is `11/24`, so a name stops at
///   [renameMaxLength].
///
/// The app keeps no pairing date, so the `PAIRED 12 NOV`, `Paired 12 Nov` and
/// `yours since Nov` lines have no source yet and no value here.
class ManageStrapController extends GetxController {
  ManageStrapController({
    required BandSessionService band,
    required AuthKeyStorage auth,
    required ConnectivityState connectivity,
    required StrapFirmwareService firmware,
    required SetupStateService setupState,
    DateTime Function()? now,
    void Function()? openConnect,
    this.scanWindow = const Duration(seconds: 15),
  }) : _band = band,
       _openConnect =
           openConnect ??
           (() => unawaited(Get.toNamed<void>(Routes.setupConnect))),
       _auth = auth,
       _connectivity = connectivity,
       _firmwareService = firmware,
       _now = now ?? DateTime.now,
       _setupState = setupState {
    _subscriptions.add(_band.snapshot.listen((_) => update()));
    _subscriptions.add(_band.batteryStatus.listen((_) => update()));
    _loading = load();
  }

  final BandSessionService _band;
  final AuthKeyStorage _auth;
  final ConnectivityState _connectivity;
  final StrapFirmwareService _firmwareService;
  final DateTime Function() _now;
  final SetupStateService _setupState;

  /// Opens setup's Connect step, the next step after a strap is picked.
  final void Function() _openConnect;

  /// How long one pair-another discovery window stays open. OpenPencil gives no
  /// duration; this matches the setup find-strap window.
  final Duration scanWindow;

  final List<StreamSubscription<Object?>> _subscriptions = [];

  /// The lowest level the firmware update accepts, from
  /// `strap.manage-strap.charge-first`.
  static const int updateMinLevel = 30;

  /// The longest strap name, from OpenPencil's `11/24` counter.
  static const int renameMaxLength = 24;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// The saved strap name and address, as last read.
  final RxnString strapName = RxnString();
  final RxnString strapMac = RxnString();

  /// The saved battery level, used when the link reports none.
  final RxnInt savedLevel = RxnInt();

  /// When the strap last finished a fetch; the `Synced` caption.
  final Rxn<DateTime> lastSyncAt = Rxn<DateTime>();

  /// The firmware value from the service, or null before it is read.
  final Rxn<StrapFirmware> firmware = Rxn<StrapFirmware>();

  /// The rename draft, limited to [renameMaxLength].
  final RxString renameDraft = ''.obs;

  /// True while the rename sheet is open.
  final RxBool renameOpen = false.obs;

  /// True while the forget sheet is open.
  final RxBool forgetOpen = false.obs;

  /// True while the pair-another sheet is open.
  final RxBool pairOpen = false.obs;

  /// Straps heard in the current pair-another window, strongest first.
  final RxList<PairCandidate> candidates = <PairCandidate>[].obs;

  /// True after a rename saved, until the next sheet or check.
  final RxBool justRenamed = false.obs;

  /// Set when the last rename save failed; Retry sends [renameDraft] again.
  final RxBool renameSaveFailed = false.obs;

  /// Set when the last pair attempt failed.
  final RxBool pairFailed = false.obs;

  /// The strap being paired; null when no pairing runs.
  final RxnString pairingId = RxnString();

  /// True while the pair-another window is open.
  final RxBool scanning = false.obs;

  /// Why the last pair-another scan could not run.
  final Rxn<Object> scanError = Rxn<Object>();

  /// True while a connect from the strap-away banner runs.
  final RxBool connecting = false.obs;

  /// Why the last connect from the banner failed.
  final RxnString connectError = RxnString();

  /// True while a forget runs, and after one failed.
  final RxBool forgetting = false.obs;
  final RxBool forgetFailed = false.obs;

  /// Set when the last firmware check failed.
  final RxBool firmwareCheckFailed = false.obs;

  final Rx<FirmwarePhase> firmwarePhase = FirmwarePhase.idle.obs;

  /// True once a firmware check has completed in this session.
  final RxBool firmwareChecked = false.obs;

  final _proximity = StrapProximityTracker();
  final Map<String, BandScanHit> _heard = <String, BandScanHit>{};
  StreamSubscription<List<BandScanHit>>? _scanHits;

  Future<void>? _loading;
  Future<void>? _renameInFlight;
  Future<void>? _checkInFlight;
  Future<void>? _installInFlight;
  Future<void>? _pairInFlight;
  Future<void>? _forgetInFlight;
  Future<void>? _scanStrapInFlight;
  int _generation = 0;

  /// Completes when the first [load] finishes; tests use it.
  Future<void> get loaded => _loading ?? Future<void>.value();

  /// The live level when the link has it, else the saved one.
  int? get level => _band.batteryStatus.value?.level ?? savedLevel.value;

  bool get strapConnected => _band.snapshot.value.isConnected;

  bool get offline => _connectivity.offline.value;

  /// `HELIO ..A3F2` from the saved name and MAC.
  String get strapLabel => buildStrapLabel(strapName.value, strapMac.value);

  /// The hero name: the saved name, or the MAC suffix when unnamed.
  String get heroName {
    final name = (strapName.value ?? '').trim();
    return name.isEmpty ? '..${strapMacSuffix(strapMac.value)}' : name;
  }

  /// The hero id line, e.g. `..A3F2`.
  String get heroId => strapMacSuffix(strapMac.value).isEmpty
      ? ''
      : '..${strapMacSuffix(strapMac.value)}';

  /// The clock the page formats against.
  DateTime get now => _now();

  /// The state OpenPencil draws. The first match wins:
  /// 1. the rename sheet is saving, 2. it failed, 3. it is open,
  /// 4. the forget sheet is open, 5. the pair sheet is open,
  /// 6. the firmware is installing, 7. the install failed, 8. it finished,
  /// 9. a check is running, 10. a rename just saved,
  /// 11. the phone is offline (not in release, which checks no firmware),
  /// 12. the strap link is not connected,
  /// 13. an update is offered and the level is below [updateMinLevel],
  /// 14. an update is offered, 15. a check found nothing new,
  /// 16. the details page.
  ManageStrapState get state {
    if (renameOpen.value && _renameInFlight != null) {
      return ManageStrapState.renameSaving;
    }
    if (renameOpen.value && renameSaveFailed.value) {
      return ManageStrapState.renameFailed;
    }
    if (renameOpen.value) return ManageStrapState.rename;
    if (forgetOpen.value) return ManageStrapState.forgetConfirm;
    if (pairOpen.value) return ManageStrapState.pairAnother;
    switch (firmwarePhase.value) {
      case FirmwarePhase.installing:
        return ManageStrapState.installing;
      case FirmwarePhase.failed:
        return ManageStrapState.failed;
      case FirmwarePhase.done:
        return ManageStrapState.done;
      case FirmwarePhase.checking:
        return ManageStrapState.firmwareChecking;
      case FirmwarePhase.idle:
        break;
    }
    if (justRenamed.value) return ManageStrapState.renamed;
    if (offline && !releaseHiddenControls) return ManageStrapState.offline;
    if (!strapConnected) return ManageStrapState.strapAway;
    final value = firmware.value;
    if (firmwareChecked.value && value != null) {
      if (value.hasUpdate) {
        final level = this.level;
        if (level != null && level < updateMinLevel) {
          return ManageStrapState.chargeFirst;
        }
        return ManageStrapState.updateAvailable;
      }
      return ManageStrapState.upToDate;
    }
    return ManageStrapState.details;
  }

  /// Progress the install has reached, 0 to 100; null before it starts.
  int? get installPct => firmware.value?.installPct;

  /// Reads the saved name, address, level and sync time, then the firmware.
  /// A reply from an older load never replaces a newer one.
  Future<void> load() {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    return _loading = _load(generation);
  }

  Future<void> _load(int generation) async {
    try {
      final name = await _auth.readName();
      final mac = await _auth.readMac();
      final saved = await _auth.readBattery();
      final synced = await _auth.readLastFetchAt();
      if (generation != _generation) return;
      strapName.value = name;
      strapMac.value = mac;
      savedLevel.value = saved;
      lastSyncAt.value = synced;
    } catch (_) {
      if (generation != _generation) return;
    }
    try {
      final value = await _firmwareService.fetch();
      if (generation != _generation) return;
      firmware.value = value;
    } catch (_) {
      if (generation != _generation) return;
      firmware.value = null;
    }
    if (generation != _generation) return;
    status.value = LoadStatus.ready;
    update();
  }

  void openRename() {
    renameDraft.value = strapName.value ?? '';
    renameSaveFailed.value = false;
    justRenamed.value = false;
    renameOpen.value = true;
  }

  void cancelRename() {
    renameOpen.value = false;
    renameSaveFailed.value = false;
  }

  /// Limits the draft to [renameMaxLength].
  void updateRenameDraft(String value) {
    renameDraft.value = value.length > renameMaxLength
        ? value.substring(0, renameMaxLength)
        : value;
  }

  /// Saves the draft name. A second tap while one save is open returns the
  /// open one; a failure keeps the old name and Retry sends the draft again.
  Future<void> saveRename() {
    final open = _renameInFlight;
    if (open != null) return open;
    final draft = renameDraft.value.trim();
    if (draft.isEmpty) return Future<void>.value();
    renameSaveFailed.value = false;
    final call = _auth
        .saveName(draft)
        .then((_) {
          strapName.value = draft;
          renameOpen.value = false;
          justRenamed.value = true;
          firmwareChecked.value = false;
          update();
        })
        .catchError((Object _) {
          renameSaveFailed.value = true;
          update();
        })
        .whenComplete(() => _renameInFlight = null);
    _renameInFlight = call;
    update();
    return call;
  }

  /// Sends the draft again after a failed save.
  Future<void> retryRename() => saveRename();

  /// Hides the Renamed toast.
  void dismissRenamed() => justRenamed.value = false;

  void openForget() {
    forgetFailed.value = false;
    forgetOpen.value = true;
    justRenamed.value = false;
  }

  void cancelForget() => forgetOpen.value = false;

  /// Forgets the strap through [SetupStateService.forgetStrap], which drops
  /// the link, deletes the key, address and name and re-reads the key status;
  /// the setup gate then moves the app to the Auth key step. A second tap
  /// while one runs returns the open call. A failure sets [forgetFailed] and
  /// keeps the sheet open, so the same button tries again.
  Future<void> confirmForget() {
    final open = _forgetInFlight;
    if (open != null) return open;
    late final Future<void> call;
    call = _forget().whenComplete(() {
      if (identical(_forgetInFlight, call)) _forgetInFlight = null;
    });
    _forgetInFlight = call;
    return call;
  }

  Future<void> _forget() async {
    forgetting.value = true;
    forgetFailed.value = false;
    try {
      await _setupState.forgetStrap();
      forgetOpen.value = false;
    } catch (error) {
      AppLogger.instance.log(
        'Forget strap failed',
        tag: 'manage-strap',
        error: error,
      );
      forgetFailed.value = true;
    } finally {
      forgetting.value = false;
    }
  }

  /// Connects to the paired strap again after it went out of range. A second
  /// call while one runs returns the open one; a failure sets [connectError].
  Future<void> scanStrap() {
    final open = _scanStrapInFlight;
    if (open != null) return open;
    late final Future<void> call;
    call = _connect().whenComplete(() {
      if (identical(_scanStrapInFlight, call)) _scanStrapInFlight = null;
    });
    _scanStrapInFlight = call;
    return call;
  }

  Future<void> _connect() async {
    connecting.value = true;
    connectError.value = null;
    try {
      (await _band.open(BandSessionOp.strapConfig)).release();
    } on BandUnavailable catch (error) {
      connectError.value = error.message;
    } catch (error) {
      AppLogger.instance.log(
        'Strap connect failed',
        tag: 'manage-strap',
        error: error,
      );
      connectError.value = bandFailureMessage(BandFailure.unreachable);
    } finally {
      connecting.value = false;
    }
  }

  /// Starts looking for another strap. A second call while scanning returns
  /// the open window.
  Future<void> startPair() async {
    if (pairOpen.value) return;
    pairOpen.value = true;
    pairFailed.value = false;
    justRenamed.value = false;
    candidates.clear();
    _heard.clear();
    _scanHits ??= _band.scanResults.listen(_collect);
    await scanAgain();
  }

  /// Runs one more window in the open pair sheet; also the first one.
  Future<void> scanAgain() async {
    if (scanning.value) return;
    scanning.value = true;
    pairFailed.value = false;
    scanError.value = null;
    try {
      await _band.startScan(window: scanWindow);
    } catch (error) {
      AppLogger.instance.log(
        'Pair scan failed',
        tag: 'manage-strap',
        error: error,
      );
      scanError.value = error;
    } finally {
      scanning.value = false;
    }
  }

  void _collect(List<BandScanHit> hits) {
    if (!pairOpen.value) return;
    for (final hit in hits) {
      if (!isStrapName(hit.name)) continue;
      _heard[hit.id] = hit;
      _proximity.add(hit.id, hit.rssi);
    }
    final list = _heard.values.toList()
      ..sort((a, b) => b.rssi.compareTo(a.rssi));
    candidates.assignAll([
      for (final hit in list)
        PairCandidate(
          id: hit.id,
          name: hit.name,
          rssi: hit.rssi,
          near: _proximity.stateOf(hit.id) == StrapProximity.near,
        ),
    ]);
  }

  /// Saves [candidate] as the paired strap, closes the sheet and opens the
  /// Connect step. A second tap while one save is open returns the open one; a
  /// failure keeps the sheet.
  Future<void> pairWith(PairCandidate candidate) {
    final open = _pairInFlight;
    if (open != null) return open;
    pairingId.value = candidate.id;
    pairFailed.value = false;
    final call = _band
        .pairWith(candidate.id, name: candidate.name)
        .then((_) async {
          pairFailed.value = false;
          await stopPair();
          strapName.value = candidate.name;
          strapMac.value = candidate.id;
          update();
          _openConnect();
        })
        .catchError((Object _) {
          pairFailed.value = true;
          update();
        })
        .whenComplete(() {
          pairingId.value = null;
          _pairInFlight = null;
        });
    _pairInFlight = call;
    return call;
  }

  /// Stops scanning and closes the pair sheet.
  Future<void> stopPair() async {
    pairOpen.value = false;
    scanning.value = false;
    await _scanHits?.cancel();
    _scanHits = null;
    try {
      await _band.stopScan();
    } catch (_) {
      // The window ends on its own; a failed stop changes nothing here.
    }
  }

  /// Checks for a firmware update. A second call while one runs returns the
  /// open one; a failure keeps the last value.
  Future<void> checkFirmware() {
    final open = _checkInFlight;
    if (open != null) return open;
    firmwarePhase.value = FirmwarePhase.checking;
    firmwareCheckFailed.value = false;
    justRenamed.value = false;
    final call = _firmwareService
        .check(at: _now())
        .then((value) {
          firmware.value = value;
          firmwareChecked.value = true;
          firmwarePhase.value = FirmwarePhase.idle;
        })
        .catchError((Object _) {
          firmwareCheckFailed.value = true;
          firmwarePhase.value = FirmwarePhase.idle;
        })
        .whenComplete(() {
          _checkInFlight = null;
          update();
        });
    _checkInFlight = call;
    return call;
  }

  /// Installs the offered update. A second call while one runs returns the
  /// open one; a failure keeps the old version and Retry installs again.
  Future<void> installUpdate() {
    final open = _installInFlight;
    if (open != null) return open;
    firmwarePhase.value = FirmwarePhase.installing;
    final call = _firmwareService
        .install()
        .then((value) {
          firmware.value = value;
          firmwarePhase.value = FirmwarePhase.done;
        })
        .catchError((Object _) {
          firmwarePhase.value = FirmwarePhase.failed;
        })
        .whenComplete(() {
          _installInFlight = null;
          update();
        });
    _installInFlight = call;
    return call;
  }

  /// Installs again after a failure.
  Future<void> retryInstall() => installUpdate();

  /// Dismisses the update card or the finished screen; Later and Next.
  void dismissUpdate() {
    firmwarePhase.value = FirmwarePhase.idle;
    firmwareChecked.value = false;
    firmwareCheckFailed.value = false;
    update();
  }

  @override
  void onClose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    unawaited(_scanHits?.cancel());
    _scanHits = null;
    super.onClose();
  }
}

/// How far the firmware flow has got; idle is no action running.
enum FirmwarePhase { idle, checking, installing, failed, done }
