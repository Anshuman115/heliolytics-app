import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/ui/components/helio_orb_bar.dart';
import 'package:heliolytics/health/day_async_body.dart';
import 'package:heliolytics/health/day_top_bar.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/app/modules/strap/controllers/live_hr_provider.dart';
import 'package:heliolytics/health/data/metric_trend_provider.dart';
import 'package:heliolytics/health/monitor/health_monitor_readings.dart';
import 'package:heliolytics/health/monitor/health_metric_grid.dart';
import 'package:heliolytics/app/modules/strap/views/live_hr_button.dart';
import 'package:heliolytics/health/heart_rate/heart_rate_day_section.dart';
import 'package:heliolytics/health/heart_rate/heart_rate_summary.dart';
import 'package:heliolytics/app/modules/strap/views/live_hr_screen_lifecycle.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';

class HealthMonitorScreen extends ConsumerStatefulWidget {
  final String dayKey;

  const HealthMonitorScreen({super.key, required this.dayKey});

  @override
  ConsumerState<HealthMonitorScreen> createState() =>
      _HealthMonitorScreenState();
}

class _HealthMonitorScreenState extends ConsumerState<HealthMonitorScreen>
    with LiveHrScreenLifecycle<HealthMonitorScreen> {

  @override
  Widget build(BuildContext context) {
    final bundleAsync = ref.watch(dayBundleProvider(widget.dayKey));
    final live = ref.watch(liveHrProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          DayTopBar(
            dayKey: widget.dayKey,
            showBack: true,
            safeTop: true,
            onDayChanged: (day) => Get.offNamed(Routes.healthMonitor(day)),
            actions: [LiveHrButton(live: live)],
          ),
          Expanded(
            child: DayAsyncBody(
              dayKey: widget.dayKey,
              value: bundleAsync,
              data: (bundle) => _body(ref, bundle),
            ),
          ),
        ],
      ),
      bottomNavigationBar: HelioOrbBar(
        onOrbTap: () => Get.toNamed(Routes.profileView),
      ),
    );
  }

  Widget _body(WidgetRef ref, DayBundle bundle) {
    return DayAsyncBody(
      dayKey: widget.dayKey,
      value: ref.watch(metricComparisonProvider(widget.dayKey)),
      scrollable: false,
      data: (allDays) => ListView(
          padding: const EdgeInsets.fromLTRB(
            HelioSpacing.lg,
            HelioSpacing.lg,
            HelioSpacing.lg,
            HelioSpacing.shellContentBottomPadding,
          ),
          children: [
            HeartRateSummary(day: bundle.day, dayKey: widget.dayKey),
            const SizedBox(height: HelioSpacing.md),
            HealthMetricGrid(
              readings: bundle.day == null
                  ? const []
                  : buildHealthReadings(day: bundle.day!, allDays: allDays),
              dayKey: widget.dayKey,
            ),
            const SizedBox(height: HelioSpacing.xl),
            HeartRateDaySection(
              dayKey: widget.dayKey,
              definition: MetricCatalog.continuousHr,
            ),
            const SizedBox(height: HelioSpacing.xl),
          ],
      ),
    );
  }
}
