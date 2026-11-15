import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heliolytics/core/routes.dart';
import 'package:heliolytics/ui/components/helio_cloud_banner.dart';
import 'package:heliolytics/ui/components/helio_empty_state.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/health/data/day_bundle.dart';
import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/health/home/home_activities_section.dart';
import 'package:heliolytics/health/home/home_daily_insight.dart';
import 'package:heliolytics/health/monitor/home_health_scores_section.dart';
import 'package:heliolytics/health/home/home_my_day_section.dart';
import 'package:heliolytics/health/home/home_primary_rings.dart';
import 'package:heliolytics/health/home/home_status_row.dart';
import 'package:heliolytics/health/home/home_sleep_summary_card.dart';
import 'package:heliolytics/health/home/home_top_bar.dart';
import 'package:heliolytics/health/data/selected_day_provider.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';
import 'package:heliolytics/health/day_async_body.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({
    super.key,
    required this.onOpenSettings,
    required this.onOpenActivity,
  });

  final VoidCallback onOpenSettings;
  final VoidCallback onOpenActivity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dayKey = ref.watch(selectedDayKeyProvider);
    final bundleAsync = ref.watch(dayBundleProvider(dayKey));

    return Column(
      children: [
        HomeTopBar(dayKey: dayKey),
        Expanded(
          child: DayAsyncBody(
            dayKey: dayKey,
            value: bundleAsync,
            data: (bundle) => _body(context, bundle, dayKey),
          ),
        ),
      ],
    );
  }

  Widget _body(
    BuildContext context,
    DayBundle bundle,
    String dayKey,
  ) {
    final day = bundle.day;
    if (day == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(HelioSpacing.lg),
        children: [
          const HelioCloudBanner(),
          HelioEmptyState(
            icon: Icons.insights_outlined,
            title: 'No metrics yet',
            message: 'Sync your strap to load health data.',
            actionLabel: 'Open Settings',
            onAction: onOpenSettings,
          ),
        ],
      );
    }

    void open(String id) => context.push(Routes.metric(dayKey, id));

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        HelioSpacing.lg,
        0,
        HelioSpacing.lg,
        HelioSpacing.shellContentBottomPadding,
      ),
      children: [
        const HelioCloudBanner(),
        HomePrimaryRings(
          day: day,
          onRingTap: open,
          definitions: [MetricCatalog.sleep, MetricCatalog.readiness, MetricCatalog.load],
        ),
        const SizedBox(height: HelioSpacing.sm),
        HomeDailyInsight(day: day, onTap: () => open('readiness')),
        const SizedBox(height: HelioSpacing.lg),
        HomeStatusRow(
          day: day,
          definitions: [
            MetricCatalog.restingHr, MetricCatalog.hrv, MetricCatalog.spo2,
            MetricCatalog.stress, MetricCatalog.temperature,
          ],
          onHealthTap: () => context.push(Routes.healthMonitor(dayKey)),
          onStressTap: () => context.push(Routes.stress(dayKey)),
        ),
        const SizedBox(height: HelioSpacing.xl),
        HomeMyDaySection(
          day: day,
          onTap: () => open('readiness'),
          onAddTap: onOpenActivity,
        ),
        if (bundle.mainSleep != null || day.sleepScore != null || day.sleepMins != null) ...[
          const SizedBox(height: HelioSpacing.lg),
          HomeSleepSummaryCard(
            bundle: bundle,
            onTap: () => context.push(Routes.metric(dayKey, 'sleep')),
          ),
        ],
        const SizedBox(height: HelioSpacing.xl),
        HomeActivitiesSection(bundle: bundle),
        const SizedBox(height: HelioSpacing.xl),
        HomeHealthScoresSection(dayKey: dayKey, bundle: bundle),
      ],
    );
  }

}
