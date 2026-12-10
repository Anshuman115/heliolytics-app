import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/ui/components/helio_top_bar.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/band_alerts_runtime.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/band_alerts/band_alerts_provider.dart';
import 'package:heliolytics/band_alerts/band_alerts_readiness_bar.dart';

class BandAlertsSettingsScreen extends ConsumerWidget {
  const BandAlertsSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(bandAlertsProvider);
    final cfg = alerts.config;
    final checklist = alerts.readiness.checklist(cfg);
    final busy = alerts.isLoading;

    return Scaffold(
      appBar: const HelioTopBar(showBack: true, title: 'Band Alerts'),
      body: ListView(
        padding: const EdgeInsets.all(HelioSpacing.lg),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(_subtitle(alerts),
                    style: HelioTypography.bodyMuted.copyWith(fontSize: 12)),
              ),
              Switch.adaptive(
                value: cfg.enabled,
                onChanged: busy
                    ? null
                    : (v) async {
                        final ok = await ref.read(bandAlertsProvider.notifier).setEnabled(v);
                        if (!context.mounted) return;
                        if (!ok && v) {
                          final msg = ref.read(bandAlertsProvider).errorMessage;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(msg ?? 'Complete setup before enabling')),
                          );
                        }
                      },
              ),
            ],
          ),
          if (alerts.errorMessage != null) ...[
            const SizedBox(height: HelioSpacing.sm),
            Text(alerts.errorMessage!,
                style: HelioTypography.bodyMuted.copyWith(color: HelioColors.error, fontSize: 12)),
          ],
          if (alerts.runtime == BandAlertsRuntime.waitingForStrap ||
              alerts.runtime == BandAlertsRuntime.busy) ...[
            const SizedBox(height: HelioSpacing.xs),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => ref.read(bandAlertsProvider.notifier).retry(),
                child: const Text('Retry'),
              ),
            ),
          ],
          if (cfg.enabled && alerts.lastForwardStatus != null) ...[
            const SizedBox(height: HelioSpacing.sm),
            Text(alerts.lastForwardStatus!, style: HelioTypography.bodyMuted.copyWith(fontSize: 11)),
          ],
          if (!cfg.enabled || !alerts.isReady) ...[
            const SizedBox(height: HelioSpacing.md),
            BandAlertsReadinessBar(
              items: checklist,
              onFixTap: () => ref.read(bandAlertsProvider.notifier).requestPermissions(),
            ),
          ],
          const SizedBox(height: HelioSpacing.md),
          _toggleRow('Forward calls', cfg.forwardCalls,
              busy ? null : (v) => ref.read(bandAlertsProvider.notifier).setForwardCalls(v)),
          if (cfg.forwardCalls) ...[
            const SizedBox(height: HelioSpacing.sm),
            _callPatternRow(context),
          ],
          const SizedBox(height: HelioSpacing.sm),
          _appsRow(context, cfg.allowedPackages.length),
          if (cfg.canSelectCallsOnly) ...[
            const SizedBox(height: HelioSpacing.sm),
            _callsOnlyChip(ref, cfg.callsOnly, busy),
          ],
        ],
      ),
    );
  }

  String _subtitle(BandAlertsState alerts) {
    switch (alerts.runtime) {
      case BandAlertsRuntime.forwarding:
        return 'Forwarding active — strap connected.';
      case BandAlertsRuntime.waitingForStrap:
        return 'Waiting for your strap. Alerts stay on.';
      case BandAlertsRuntime.busy:
        return 'Strap busy. Alerts stay on; retry when it is free.';
      case BandAlertsRuntime.actionNeeded:
        return 'Set up permissions and choose what to forward.';
      case BandAlertsRuntime.off:
        return alerts.isReady
            ? 'Forward calls and app notifications to your strap.'
            : 'Set up permissions and choose what to forward.';
    }
  }

  Widget _toggleRow(String label, bool value, ValueChanged<bool>? onChanged) {
    return Row(
      children: [
        Expanded(child: Text(label, style: HelioTypography.body.copyWith(fontSize: 14))),
        Switch.adaptive(value: value, onChanged: onChanged),
      ],
    );
  }

  Widget _callPatternRow(BuildContext context) {
    return InkWell(
      onTap: () => Get.toNamed(Routes.settingsBandAlertsCallPattern),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: HelioSpacing.xs),
        child: Row(
          children: [
            Expanded(child: Text('Call vibration pattern', style: HelioTypography.body.copyWith(fontSize: 14))),
            const Icon(Icons.waves, size: 18, color: HelioColors.textMuted),
            const SizedBox(width: HelioSpacing.xs),
            const Icon(Icons.chevron_right, size: 18, color: HelioColors.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _appsRow(BuildContext context, int count) {
    return InkWell(
      onTap: () => Get.toNamed(Routes.settingsBandAlertsApps),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: HelioSpacing.xs),
        child: Row(
          children: [
            Expanded(child: Text('Allowed apps', style: HelioTypography.body.copyWith(fontSize: 14))),
            Text(count == 0 ? 'None' : '$count selected', style: HelioTypography.bodyMuted.copyWith(fontSize: 12)),
            const Icon(Icons.chevron_right, size: 18, color: HelioColors.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _callsOnlyChip(WidgetRef ref, bool selected, bool busy) {
    return Align(
      alignment: Alignment.centerLeft,
      child: FilterChip(
        label: const Text('Calls only'),
        selected: selected,
        onSelected: busy ? null : (v) => ref.read(bandAlertsProvider.notifier).setCallsOnly(v),
      ),
    );
  }
}
