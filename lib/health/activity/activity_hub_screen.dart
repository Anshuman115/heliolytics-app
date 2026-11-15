import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/health/day_async_body.dart';
import 'package:heliolytics/health/day_top_bar.dart';
import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/health/data/detail_metrics_provider.dart';
import 'package:heliolytics/health/data/selected_day_provider.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/health/activity/activity_overview_body.dart';

class ActivityHubScreen extends ConsumerWidget {
  const ActivityHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dayKey = ref.watch(selectedDayKeyProvider);
    final day = ref.watch(dayBundleProvider(dayKey));
    final detail = ref.watch(detailMetricsProvider(dayKey));

    return Column(
      children: [
        DayTopBar(
          dayKey: dayKey,
          actions: [
            Tooltip(
              message: 'Strain details',
              child: IconButton(
                icon: const Icon(Icons.info_outline, size: 30),
                color: HelioColors.textSecondary,
                onPressed: () => _showInfo(context),
              ),
            ),
          ],
        ),
        Expanded(
          child: DayAsyncBody(
            dayKey: dayKey,
            value: day,
            data: (bundle) => ActivityOverviewBody(
              bundle: bundle,
              heartRate: detail.valueOrNull?.heartRateFor(dayKey) ?? const [],
            ),
          ),
        ),
      ],
    );
  }


  void _showInfo(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: HelioColors.surface,
      builder: (_) => const Padding(
        padding: EdgeInsets.all(HelioSpacing.xl),
        child: Text(
          'Strain reflects cardiovascular load from elevated heart rate and movement. Use the zone split and weekly pattern together.',
          style: TextStyle(color: HelioColors.textPrimary, fontSize: 16),
        ),
      ),
    );
  }
}
