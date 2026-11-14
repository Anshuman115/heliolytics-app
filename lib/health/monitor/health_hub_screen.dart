import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/core/constants.dart';
import 'package:go_router/go_router.dart';
import 'package:heliolytics/ui/components/helio_loading.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/components/helio_top_bar.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/health/data/health_data_refresh_coordinator.dart';
import 'package:heliolytics/strap/live_hr/live_hr_provider.dart';
import 'package:heliolytics/health/data/selected_day_provider.dart';
import 'package:heliolytics/health/data/day_metric.dart';
import 'package:heliolytics/health/recovery/readiness_components.dart';
import 'package:heliolytics/ui/error_view.dart';
import 'package:heliolytics/health/monitor/health_baseline_card.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/ui/day_picker.dart';
import 'package:heliolytics/ui/formatters.dart';
import 'package:heliolytics/health/monitor/health_signals_card.dart';
import 'package:heliolytics/strap/live_hr/live_hr_button.dart';
import 'package:heliolytics/health/home/home_health_scores_section.dart';

class HealthHubScreen extends ConsumerStatefulWidget {
  const HealthHubScreen({super.key});

  @override
  ConsumerState<HealthHubScreen> createState() => _HealthHubScreenState();
}

class _HealthHubScreenState extends ConsumerState<HealthHubScreen> {
  @override
  void deactivate() {
    final live = ref.read(liveHrProvider);
    if (live.isLive || live.isConnecting) {
      ref.read(liveHrProvider.notifier).stopMonitoring();
    }
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) {
    final dayKey = ref.watch(selectedDayKeyProvider) ?? todayDayKey();
    final bundle = ref.watch(dayBundleProvider(dayKey));
    final live = ref.watch(liveHrProvider);
    return Column(
      children: [
        HelioTopBar(
          safeTop: false,
          dayLabel: formatNavDayLabel(dayKey),
          onPrevDay: () => shiftSelectedDay(ref, -1),
          onNextDay: () => shiftSelectedDay(ref, 1),
          canGoNext: dayKey != todayDayKey(),
          onDateTap: () async {
            final selected = await pickDay(context, dayKey: dayKey);
            if (selected != null) selectDay(ref, selected);
          },
          actions: [LiveHrButton(live: live)],
        ),
        Expanded(
          child: bundle.when(
            loading: () => const HelioLoading(),
            error: (error, _) => ErrorView(
              error: error,
              onRetry: () => ref
                  .read(healthDataRefreshCoordinatorProvider)
                  .refreshDay(dayKey),
            ),
            data: (data) => ListView(
              padding: const EdgeInsets.fromLTRB(
                HelioSpacing.lg,
                HelioSpacing.md,
                HelioSpacing.lg,
                shellContentBottomPadding,
              ),
              children: [
                if (data.day == null)
                  _emptyHealthCard(context, dayKey)
                else ...[
                  if (_hasBaseline(data.day!))
                    HealthBaselineCard(
                      hrv: data.day!.hrvRmssd,
                      restingHr: data.day!.restingHr,
                      onTap: () => context.push('/health/$dayKey'),
                    )
                  else
                    _emptyHealthCard(context, dayKey),
                  const SizedBox(height: HelioSpacing.xl),
                  _recoverySection(data.day!),
                  const SizedBox(height: HelioSpacing.xl),
                  HealthMonitorRow(
                    title: 'Stress monitor',
                    subtitle: data.day!.stressAvg == null
                        ? 'No stress reading yet'
                        : 'Average ${data.day!.stressAvg!.toStringAsFixed(1)} today',
                    icon: Icons.psychology_outlined,
                    color: HelioColors.strainBlue,
                    onTap: () => context.push('/stress/$dayKey'),
                  ),
                  const SizedBox(height: HelioSpacing.xl),
                  Text('TODAY\'S SIGNALS', style: HelioTypography.sectionTitle),
                  const SizedBox(height: HelioSpacing.sm),
                  HelioSurfaceCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        HealthSignalRow(
                          dayKey: dayKey,
                          label: 'HRV',
                          value: data.day!.hrvRmssd,
                          unit: 'ms',
                          metricId: 'hrv',
                        ),
                        HealthSignalRow(
                          dayKey: dayKey,
                          label: 'Resting heart rate',
                          value: data.day!.restingHr,
                          unit: 'bpm',
                          metricId: 'rhr',
                        ),
                        HealthSignalRow(
                          dayKey: dayKey,
                          label: 'Respiratory rate',
                          value: data.day!.respRate,
                          unit: 'br/min',
                          metricId: 'resp_rate',
                        ),
                        HealthSignalRow(
                          dayKey: dayKey,
                          label: 'Blood oxygen',
                          value: data.day!.hasMeasuredSpo2 ? data.day!.spo2Avg : null,
                          unit: '%',
                          metricId: 'spo2',
                          last: true,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: HelioSpacing.xl),
                HomeHealthScoresSection(dayKey: dayKey),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _recoverySection(DayMetric day) {
    final hrv = day.hrvRmssd;
    final restingHr = day.restingHr;
    final spo2 = day.hasMeasuredSpo2 ? day.spo2Avg : null;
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
          Row(
            children: [
              _recoveryValue(
                hrv,
                'HRV',
                'ms',
                Icons.favorite_outline,
                hrv != null && hrv >= 67
                    ? HelioColors.recoveryHigh
                    : HelioColors.textMuted,
              ),
              const Spacer(),
              _recoveryValue(
                restingHr,
                'RHR',
                'bpm',
                Icons.accessibility,
                restingHr != null && restingHr <= 80
                    ? HelioColors.optimalGreen
                    : HelioColors.textMuted,
              ),
            ],
          ),
          const SizedBox(height: HelioSpacing.md),
          Row(
            children: [
              _recoveryValue(
                day.respRate,
                'RR',
                'br/min',
                Icons.remove,
                HelioColors.textMuted,
              ),
              const Spacer(),
              _recoveryValue(
                spo2,
                'SpO2',
                '%',
                Icons.air,
                spo2 != null && spo2 >= 95
                    ? HelioColors.optimalGreen
                    : HelioColors.textMuted,
              ),
            ],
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
      onTap: () => context.push('/health/$dayKey'),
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
      switch (band) {
        ReadinessBand.good => 'HIGH',
        ReadinessBand.fair => 'MODERATE',
        ReadinessBand.low => 'LOW',
      },
      style: HelioTypography.capsLabel.copyWith(
        color: recoveryColorForBand(band),
      ),
    );
  }

  Widget _recoveryValue(
    num? value,
    String label,
    String unit,
    IconData icon,
    Color color,
  ) => Expanded(
    child: Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: HelioSpacing.sm),
        Expanded(
          child: Text(
            value != null ? value.toStringAsFixed(0) : '—',
            style: HelioTypography.body.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
        const SizedBox(width: HelioSpacing.sm),
        Text(
          label,
          style: HelioTypography.capsLabel.copyWith(fontSize: 10, color: color),
        ),
        const SizedBox(width: HelioSpacing.xs),
        Text(
          unit,
          style: HelioTypography.capsLabel.copyWith(
            fontSize: 10,
            color: HelioColors.textMuted,
          ),
        ),
      ],
    ),
  );

  Widget _recoveryExplanation(DayMetric day) {
    final band = day.readinessBand;
    if (band == null) {
      return const Text(
        'Recovery has no scored band for this day.',
        style: TextStyle(color: HelioColors.textMuted, fontSize: 13),
      );
    }
    return Text(switch (band) {
      ReadinessBand.good =>
        'Strong overnight baseline, ideal for a hard training session today.',
      ReadinessBand.fair =>
        'Recovery is moderate, keep training intensity steady and prioritize sleep tonight.',
      ReadinessBand.low =>
        'Recovery is low, keep training easy and make sleep the main focus tonight.',
    }, style: TextStyle(color: recoveryColorForBand(band), fontSize: 13));
  }
}
