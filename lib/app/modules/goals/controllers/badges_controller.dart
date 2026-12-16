import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/rewards.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/rewards_service.dart';
import 'package:heliolytics/app/data/services/storage/badge_seen_storage.dart';

/// The Badges page states OpenPencil draws, in priority order.
enum BadgesPageState {
  /// The first load is still running and nothing is shown yet.
  loading,

  /// The load threw and nothing was ever loaded.
  failed,

  /// A badge that is not earned yet is open in the sheet.
  lockedSheet,

  /// An earned badge is open in the sheet.
  badgeSheet,

  /// The hero, the legend and the badge groups.
  groups,
}

/// Goals & recaps > Badges: every badge by group, its sheet, and the toast for
/// the badges earned since the owner last saw the page.
///
/// The page state priority is: loading, failed, locked sheet, badge sheet,
/// groups. A retry that runs over a loaded page keeps the groups drawn, and a
/// failure after a good load keeps the last list with [loadFailed] set. Just
/// earned is not a page state: [justEarned] and the toast are drawn on top of
/// the groups.
class BadgesController extends GetxController {
  BadgesController({
    required RewardsService rewards,
    required BadgeSeenStorage seen,
  }) : _rewards = rewards,
       _seen = seen;

  final RewardsService _rewards;
  final BadgeSeenStorage _seen;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<Badges> badges = Rxn<Badges>();

  /// True when the last load failed but an earlier list is still drawn.
  final RxBool loadFailed = false.obs;

  /// The stored newest seen badge time, as read at this visit's load.
  final Rxn<DateTime> lastSeen = Rxn<DateTime>();

  /// The earned badges newer than [lastSeen], newest first.
  final RxList<Badge> justEarned = <Badge>[].obs;

  /// The newest just-earned badge, or null when there is none.
  final Rxn<Badge> toastBadge = Rxn<Badge>();

  /// False once the toast is dismissed for this visit.
  final RxBool toastVisible = true.obs;

  /// The badge open in the sheet, or null when the sheet is closed.
  final RxnString openBadgeId = RxnString();

  int _generation = 0;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the badge list and the stored seen time together. Retry repeats
  /// this same read. A reply from an older call is dropped.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    final seenRead = _readSeen(generation);
    try {
      final list = await _rewards.fetchBadges();
      if (generation != _generation) return;
      final seen = await seenRead;
      if (generation != _generation) return;
      badges.value = list;
      lastSeen.value = seen;
      _markJustEarned(seen);
      loadFailed.value = false;
      status.value = LoadStatus.ready;
      await _saveSeen(generation, list);
    } on ApiException catch (error) {
      if (generation != _generation) return;
      _failed(error);
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
    } catch (error) {
      if (generation != _generation) return;
      _failed(error);
      status.value = LoadStatus.failed;
    }
  }

  void retry() => unawaited(load());

  /// The page state OpenPencil names.
  BadgesPageState get state {
    if (badges.value == null) {
      return status.value == LoadStatus.loading
          ? BadgesPageState.loading
          : BadgesPageState.failed;
    }
    final open = openBadgeValue;
    if (open != null) {
      return open.isEarned
          ? BadgesPageState.badgeSheet
          : BadgesPageState.lockedSheet;
    }
    return BadgesPageState.groups;
  }

  /// The badge open in the sheet, or null when it is closed or unknown.
  Badge? get openBadgeValue {
    final id = openBadgeId.value;
    if (id == null) return null;
    for (final badge in badges.value?.badges ?? const <Badge>[]) {
      if (badge.id == id) return badge;
    }
    return null;
  }

  /// Opens [id]'s sheet, replacing one already open.
  void openBadge(String id) {
    final known = badges.value?.badges.any((badge) => badge.id == id) ?? false;
    if (known) openBadgeId.value = id;
  }

  void closeSheet() => openBadgeId.value = null;

  /// Hides the toast; the just-earned marks stay.
  void dismissToast() => toastVisible.value = false;

  /// True while the toast is drawn.
  bool get showToast => toastVisible.value && toastBadge.value != null;

  int get earnedCount => badges.value?.progress.earned ?? 0;

  int get totalCount => badges.value?.progress.total ?? 0;

  int groupEarned(BadgeGroup group) =>
      badges.value?.inGroup(group).where((badge) => badge.isEarned).length ?? 0;

  int groupTotal(BadgeGroup group) => badges.value?.inGroup(group).length ?? 0;

  /// The groups that have badges, in OpenPencil's order.
  List<BadgeGroup> get groups =>
      BadgeGroup.values.where((group) => groupTotal(group) > 0).toList();

  Future<DateTime?> _readSeen(int generation) async {
    try {
      final seen = await _seen.read();
      return generation == _generation ? seen : null;
    } catch (error) {
      AppLogger.instance.log(
        'Badges seen read failed',
        tag: 'badges',
        error: error,
      );
      return null;
    }
  }

  /// A badge is just earned when it is earned after the stored time. On the
  /// first visit ever, with nothing stored, none is.
  void _markJustEarned(DateTime? seen) {
    final earned = (badges.value?.badges ?? const <Badge>[])
        .where((badge) => badge.isEarned)
        .toList();
    final fresh =
        seen == null
              ? <Badge>[]
              : earned.where((badge) => badge.earnedAt!.isAfter(seen)).toList()
          ..sort((a, b) => b.earnedAt!.compareTo(a.earnedAt!));
    justEarned.assignAll(fresh);
    toastBadge.value = fresh.isEmpty ? null : fresh.first;
    toastVisible.value = fresh.isNotEmpty;
  }

  /// Keeps the newest earned time as seen, after [justEarned] was computed so
  /// this visit still shows the toast.
  Future<void> _saveSeen(int generation, Badges list) async {
    DateTime? newest;
    for (final badge in list.badges) {
      final at = badge.earnedAt;
      if (at != null && (newest == null || at.isAfter(newest))) newest = at;
    }
    if (newest == null) return;
    final seen = lastSeen.value;
    if (seen != null && !newest.isAfter(seen)) return;
    try {
      if (generation != _generation) return;
      await _seen.save(newest);
    } catch (error) {
      AppLogger.instance.log(
        'Badges seen save failed',
        tag: 'badges',
        error: error,
      );
    }
  }

  void _failed(Object error) {
    loadFailed.value = true;
    AppLogger.instance.log('Badges failed', tag: 'badges', error: error);
  }
}
