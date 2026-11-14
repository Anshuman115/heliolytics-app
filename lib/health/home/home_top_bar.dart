import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heliolytics/ui/components/helio_top_bar.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';
import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/strap/link/band_session_provider.dart';
import 'package:heliolytics/health/data/selected_day_provider.dart';
import 'package:heliolytics/sync/sync_status_provider.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/ui/day_picker.dart';
import 'package:heliolytics/ui/formatters.dart';

class HomeTopBar extends ConsumerWidget {
  final String dayKey;

  const HomeTopBar({super.key, required this.dayKey});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(onboardingProvider).profile?.name;
    final battery = ref.watch(syncStatusProvider).valueOrNull?.batteryPercent;
    final day = ref.watch(dayBundleProvider(dayKey)).valueOrNull?.day;
    final connected = ref.watch(bandSessionProvider).isConnected;
    final load = day?.trainingLoad;

    return HelioTopBar(
      safeTop: false,
      showProfile: true,
      profileLabel: _initials(name),
      profileMetricLabel: load?.toStringAsFixed(1),
      onProfile: () => context.push('/profile/view'),
      dayLabel: formatNavDayLabel(dayKey),
      onPrevDay: () => shiftSelectedDay(ref, -1),
      onNextDay: () => shiftSelectedDay(ref, 1),
      onDateTap: () async {
        final selected = await pickDay(context, dayKey: dayKey);
        if (selected != null) selectDay(ref, selected);
      },
      canGoNext: dayKey != todayDayKey(),
      emphasizeDate: true,
      batteryPercent: battery,
      strapConnected: connected,
    );
  }

  String? _initials(String? name) {
    final parts = name?.trim().split(RegExp(r'\s+')) ?? const [];
    if (parts.isEmpty || parts.first.isEmpty) return null;
    if (parts.length == 1) {
      final word = parts.first;
      return word.substring(0, word.length > 1 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}
