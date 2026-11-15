import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heliolytics/core/routes.dart';
import 'package:heliolytics/ui/components/helio_orb_bar.dart';
import 'package:heliolytics/health/day_async_body.dart';
import 'package:heliolytics/health/day_top_bar.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/health/data/detail_metrics_provider.dart';
import 'package:heliolytics/health/stress/stress_day_body.dart';
import 'package:heliolytics/health/data/health_sample.dart';

class StressMonitorScreen extends ConsumerWidget {
  final String dayKey;

  const StressMonitorScreen({super.key, required this.dayKey});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundleAsync = ref.watch(dayBundleProvider(dayKey));
    // Per-minute stress lives in the lazy detail tier, not the day rollups.
    final detail = ref.watch(detailMetricsProvider(dayKey));

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          DayTopBar(
            dayKey: dayKey,
            showBack: true,
            safeTop: true,
            onDayChanged: (day) => context.replace(Routes.stress(day)),
            actions: [
              Tooltip(
                message: 'Stress settings',
                child: IconButton(
                  icon: const Icon(Icons.settings_outlined, size: 29),
                  color: HelioColors.textSecondary,
                  onPressed: () => _showSettings(context),
                ),
              ),
            ],
          ),
          Expanded(
            child: DayAsyncBody(
              dayKey: dayKey,
              value: bundleAsync,
              data: (bundle) => DayAsyncBody(
                dayKey: dayKey,
                value: detail,
                scrollable: false,
                data: (d) => StressDayBody(
                  samples: d.seriesFor(dayKey, HealthSeries.stress),
                  sleepEntries: [
                    if (bundle.mainSleep != null) bundle.mainSleep!,
                    ...bundle.naps,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: HelioOrbBar(
        onOrbTap: () => context.push(Routes.profileView),
      ),
    );
  }


  void _showSettings(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: HelioColors.surface,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(HelioSpacing.xl),
        child: Text(
          'Stress is shown on a 0-100 scale. Lower readings indicate less physiological activation.',
          style: HelioTypography.body,
        ),
      ),
    );
  }
}
