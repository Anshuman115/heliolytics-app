import 'package:flutter/material.dart';
import 'package:heliolytics/health/metric/recovery_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/health/day_async_body.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/health/day_top_bar.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/app/modules/strap/controllers/live_hr_provider.dart';
import 'package:heliolytics/health/data/selected_day_provider.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';
import 'package:heliolytics/health/monitor/health_baseline_card.dart';
import 'package:heliolytics/health/monitor/health_signals_card.dart';
import 'package:heliolytics/app/modules/strap/views/live_hr_button.dart';
import 'package:heliolytics/health/monitor/home_health_scores_section.dart';
import 'package:heliolytics/app/modules/strap/views/live_hr_screen_lifecycle.dart';

class HealthHubScreen extends ConsumerStatefulWidget {
  const HealthHubScreen({super.key});

  @override
  ConsumerState<HealthHubScreen> createState() => _HealthHubScreenState();
}

class _HealthHubScreenState extends ConsumerState<HealthHubScreen>
    with LiveHrScreenLifecycle<HealthHubScreen> {

  @override
  Widget build(BuildContext context) {
    final dayKey = ref.watch(selectedDayKeyProvider);
    final bundle = ref.watch(dayBundleProvider(dayKey));
    final live = ref.watch(liveHrProvider);
    final signals = [
      MetricCatalog.hrv, MetricCatalog.restingHr,
      MetricCatalog.respiratoryRate, MetricCatalog.spo2,
    ];
    return Column(
      children: [
        DayTopBar(
          dayKey: dayKey,
          actions: [LiveHrButton(live: live)],
        ),
        Expanded(
          child: DayAsyncBody(
            dayKey: dayKey,
            value: bundle,
            data: (data) => ListView(
              padding: const EdgeInsets.fromLTRB(
                HelioSpacing.lg,
                HelioSpacing.md,
                HelioSpacing.lg,
                HelioSpacing.shellContentBottomPadding,
              ),
              children: [
                if (data.day == null)
                  _emptyHealthCard(context, dayKey)
                else ...[
                  if (_hasBaseline(data.day!))
                    HealthBaselineCard(
                      hrv: data.day!.hrvRmssd,
                      restingHr: data.day!.restingHr,
                      onTap: () => Get.toNamed(Routes.healthMonitor(dayKey)),
                    )
                  else
                    _emptyHealthCard(context, dayKey),
                  const SizedBox(height: HelioSpacing.xl),
                  _recoverySection(data.day!, signals),
                  const SizedBox(height: HelioSpacing.xl),
                  HealthMonitorRow(
                    title: 'Stress monitor',
                    subtitle: data.day!.stressAvg == null
                        ? 'No stress reading yet'
                        : 'Average ${data.day!.stressAvg!.toStringAsFixed(1)} today',
                    icon: Icons.psychology_outlined,
                    color: HelioColors.strainBlue,
                    onTap: () => Get.toNamed(Routes.stress(dayKey)),
                  ),
                ],
                const SizedBox(height: HelioSpacing.xl),
                HomeHealthScoresSection(dayKey: dayKey, bundle: data),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _recoverySection(DayMetric day, List<MetricDef> signals) {
    return HelioSurfaceCard(
      color: HelioColors.surfaceElevated,
      padding: const EdgeInsets.all(HelioSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.autorenew, color: HelioColors.recoveryMid),
              const SizedBox(width: HelioSpacing.md),
              Text('Recovery', style: HelioTypography.sectionTitle),
              const Spacer(),
              _recoveryStatus(day),
            ],
          ),
          const SizedBox(height: HelioSpacing.lg),
          for (final definition in signals)
            HealthSignalRow(
              dayKey: day.dayKey,
              definition: definition,
              day: day,
              last: definition == signals.last,
            ),
          const SizedBox(height: HelioSpacing.md),
          _recoveryExplanation(day),
        ],
      ),
    );
  }

  bool _hasBaseline(DayMetric day) =>
      day.hrvRmssd != null || day.restingHr != null;

  Widget _emptyHealthCard(BuildContext context, String dayKey) {
    return HelioSurfaceCard(
      onTap: () => Get.toNamed(Routes.healthMonitor(dayKey)),
      color: HelioColors.surfaceElevated,
      child: Row(
        children: [
          const Icon(
            Icons.monitor_heart_outlined,
            color: HelioColors.textMuted,
            size: 28,
          ),
          const SizedBox(width: HelioSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('HEALTH MONITOR', style: HelioTypography.sectionTitle),
                const SizedBox(height: HelioSpacing.xs),
                Text(
                  'No overnight baseline yet',
                  style: HelioTypography.scoreMedium.copyWith(fontSize: 18),
                ),
                const SizedBox(height: HelioSpacing.xs),
                Text(
                  'Sync your strap to load HRV and resting heart rate.',
                  style: HelioTypography.bodyMuted,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: HelioColors.textMuted),
        ],
      ),
    );
  }

  Widget _recoveryStatus(DayMetric day) {
    final band = day.readinessBand;
    if (band == null) return Text('—', style: HelioTypography.bodyMuted);
    return Text(
      band.label,
      style: HelioTypography.capsLabel.copyWith(
        color: band.color,
      ),
    );
  }


  Widget _recoveryExplanation(DayMetric day) {
    final band = day.readinessBand;
    if (band == null) {
      return const Text(
        'Recovery has no scored band for this day.',
        style: TextStyle(color: HelioColors.textMuted, fontSize: 13),
      );
    }
    return Text(
      band.explanation,
      style: TextStyle(color: band.color, fontSize: 13),
    );
  }
}
