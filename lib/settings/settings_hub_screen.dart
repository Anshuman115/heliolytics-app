import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heliolytics/app/routes.dart';
import 'package:heliolytics/sync/sync_committer.dart';
import 'package:heliolytics/sync/sync_orchestrator.dart';
import 'package:heliolytics/api/error_messages.dart';
import 'package:heliolytics/api/config/helio_cloud_banner.dart';
import 'package:heliolytics/ui/components/helio_top_bar.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/sync/sync_status_provider.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';
import 'package:heliolytics/settings/settings_account_tile.dart';
import 'package:heliolytics/strap/health_config/strap_health_card.dart';
import 'package:heliolytics/settings/device_status_card.dart';
import 'package:heliolytics/settings/settings_menu_list.dart';
import 'package:heliolytics/api/config/api_config_storage.dart';

class SettingsHubScreen extends ConsumerWidget {
  const SettingsHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(syncOrchestratorProvider);
    final apiReady = ref.watch(apiConfiguredProvider);
    final statusAsync = ref.watch(syncStatusProvider);
    final status = statusAsync.valueOrNull;
    final profile = ref.watch(onboardingProvider).profile;
    final busy = snap.isSyncing;
    final battery = status?.batteryPercent;

    return Column(
      children: [
        const HelioTopBar(title: 'More', safeTop: false),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              HelioSpacing.lg,
              HelioSpacing.lg,
              HelioSpacing.lg,
              HelioSpacing.shellContentBottomPadding,
            ),
            children: [
              apiReady.when(
                data: (ok) =>
                    ok ? const SizedBox.shrink() : const HelioCloudBanner(),
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),
              DeviceStatusCard(
                state: snap.state,
                battery: battery,
                lastSynced: status?.lastSyncedAt,
                busy: busy,
                onSync: () => _sync(context, ref),
                onUpload: () => _upload(ref, context),
                onScan: () => context.push(SetupWizard.first),
              ),
              if (statusAsync.hasError) ...[
                const SizedBox(height: HelioSpacing.xs),
                Text(
                  'Sync status unavailable: ${statusAsync.error}',
                  style: const TextStyle(color: Colors.orange),
                ),
              ],
              const SizedBox(height: HelioSpacing.md),
              const StrapHealthCard(),
              const SizedBox(height: HelioSpacing.md),
              SettingsAccountTile(
                profile: profile,
                onTap: () => context.push(Routes.profileView),
              ),
              const SizedBox(height: HelioSpacing.xl),
              const SettingsMenuList(),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _sync(BuildContext context, WidgetRef ref) async {
    if (!await ref.read(syncOrchestratorProvider.notifier).hasSavedMac()) {
      if (!context.mounted) return;
      await context.push(SetupWizard.first);
      return;
    }
    await ref.read(syncOrchestratorProvider.notifier).connect();
  }

  Future<void> _upload(WidgetRef ref, BuildContext context) async {
    final outcome = await ref
        .read(syncOrchestratorProvider.notifier)
        .retryLastUpload();
    if (!context.mounted) return;
    final message = switch (outcome) {
      Uploaded() => 'Upload complete',
      UploadFailed(:final error) => friendlyError(error),
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}
