import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/ui/components/helio_orb_bar.dart';
import 'package:heliolytics/ui/components/helio_top_bar.dart';
import 'package:heliolytics/health/day_async_body.dart';
import 'package:heliolytics/health/day_top_bar.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';
import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/health/data/detail_metrics_provider.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/health/detail/metric_detail_body.dart';
import 'package:heliolytics/health/metric/metric_detail_hero.dart';
import 'package:heliolytics/health/metric/metric_trend_header.dart';
import 'package:heliolytics/health/metric/metric_trend_section.dart';
import 'package:heliolytics/health/sleep/sleep_hero.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';

class MetricDetailScreen extends ConsumerWidget {
  final String dayKey;
  final String metricId;

  const MetricDetailScreen({
    super.key,
    required this.dayKey,
    required this.metricId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final definition = MetricCatalog.byId(metricId);
    if (definition == null) return _unknown(context);

    final bundle = ref.watch(dayBundleProvider(dayKey));
    final detail = ref.watch(detailMetricsProvider(dayKey));
    return Scaffold(
      appBar: DayTopBar(
        dayKey: dayKey,
        showBack: true,
        safeTop: true,
        onDayChanged: (day) => Get.offNamed(Routes.metric(day, metricId)),
        actions: [
          Tooltip(
            message: definition.title,
            child: IconButton(
              icon: const Icon(Icons.info_outline, size: 30),
              color: HelioColors.textSecondary,
              onPressed: () => _showInfo(context, definition),
            ),
          ),
        ],
      ),
      body: DayAsyncBody(
        dayKey: dayKey,
        value: bundle,
        data: (data) => _loaded(definition, data, detail),
      ),
      bottomNavigationBar: HelioOrbBar(
        onOrbTap: () => Get.toNamed(Routes.profileView),
      ),
    );
  }

  Widget _loaded(
    MetricDef definition,
    DayBundle bundle,
    AsyncValue<DetailMetrics> detailAsync,
  ) {
    final detail = detailAsync.valueOrNull ?? const DetailMetrics();
    final day = bundle.day;
    final trendFirst = definition.trendFirst;
    final showRing = definition.showRing;
    return ListView(
        padding: const EdgeInsets.fromLTRB(
          HelioSpacing.lg,
          0,
          HelioSpacing.lg,
          HelioSpacing.shellContentBottomPadding,
        ),
        children: [
          if (trendFirst) ...[
            MetricTrendHeader(definition: definition),
            const SizedBox(height: HelioSpacing.xl),
            MetricTrendSection(definition: definition, anchorDayKey: dayKey),
            const SizedBox(height: HelioSpacing.xxl),
            Text(
              "DAY'S READINGS · ${formatDayLabel(dayKey)}".toUpperCase(),
              style: HelioTypography.sectionTitle,
            ),
            const SizedBox(height: HelioSpacing.md),
          ] else if (definition.body == MetricBody.sleep) ...[
            SleepHero(
              bundle: bundle,
              stressSamples: detail.seriesFor(dayKey, HealthSeries.stress),
            ),
            const SizedBox(height: HelioSpacing.xxl),
          ] else if (showRing && day != null) ...[
            MetricDetailHero(definition: definition, day: day),
            const SizedBox(height: HelioSpacing.lg),
          ],
          _detailBody(definition, bundle, detailAsync),
          if (!trendFirst && definition.supportsTrend) ...[
            const SizedBox(height: HelioSpacing.xxl),
            MetricTrendSection(definition: definition, anchorDayKey: dayKey),
          ],
        ],
    );
  }

  Widget _detailBody(
    MetricDef definition,
    DayBundle bundle,
    AsyncValue<DetailMetrics> detail,
  ) {
    Widget loaded(DetailMetrics value) => MetricDetailBody(
      definition: definition,
      bundle: bundle,
      detail: value,
      dayKey: dayKey,
    );

    if (!definition.requiresDetail) {
      return loaded(detail.valueOrNull ?? const DetailMetrics());
    }
    return DayAsyncBody(
      dayKey: dayKey,
      value: detail,
      scrollable: false,
      data: loaded,
    );
  }


  void _showInfo(BuildContext context, MetricDef definition) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: HelioColors.surface,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(HelioSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(definition.title, style: HelioTypography.scoreMedium),
            const SizedBox(height: HelioSpacing.md),
            Text(definition.detail, style: HelioTypography.bodyMuted),
            const SizedBox(height: HelioSpacing.lg),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _topBar(BuildContext context) =>
      const HelioTopBar(showBack: true);

  Widget _unknown(BuildContext context) => Scaffold(
    appBar: _topBar(context),
    body: const Center(child: Text('Unknown metric')),
  );
}
